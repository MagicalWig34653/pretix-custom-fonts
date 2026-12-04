#!/usr/bin/env bash
# Smoke-Test: Image je Architektur lokal bauen (buildx), Container starten und prüfen.
# Aufruf: scripts/smoke.sh [amd64] [arm64]      (ohne Argument: beide)
# Umgebung: SMOKE_TIMEOUT (Sekunden bis HTTP 200, Standard 2400; unter Emulation dauern die Migrationen lange)
# Es wird nichts gepusht. Entfernt werden nur die selbst gestarteten Container.
set -uo pipefail
cd "$(dirname "$0")/.."

ARCHS=("$@")
[ ${#ARCHS[@]} -gt 0 ] || ARCHS=(amd64 arm64)
TIMEOUT="${SMOKE_TIMEOUT:-2400}"
FAILED=0
CONTAINER=""

ok()   { echo "  ok    $*"; }
fail() { echo "  FAIL  $*"; FAILED=$((FAILED + 1)); }
check() { # check "Beschreibung" Befehl...
  local name="$1"; shift
  local out
  if out=$("$@" 2>&1); then ok "$name"; else fail "$name"; echo "$out" | tail -25 | sed 's/^/        /'; fi
}
cleanup() { [ -z "$CONTAINER" ] || docker rm -f -v "$CONTAINER" >/dev/null 2>&1; CONTAINER=""; }
trap cleanup EXIT
trap 'exit 130' INT TERM

echo "== Pinning und CI-Konfiguration"
if [ -f requirements.txt ] && ! grep -vE '^[[:space:]]*(#|$)' requirements.txt | grep -qvE '^[A-Za-z0-9._-]+==[0-9][A-Za-z0-9.+-]*$'; then
  ok "requirements.txt: nur exakte Versionen"
else
  fail "requirements.txt fehlt oder enthält ungepinnte Einträge"
fi
check "Dockerfile: externe Basis-Images mit Digest" \
  awk 'toupper($1)=="FROM" { i=2; while ($i ~ /^--/) i++; if ($i ~ /[:\/]/ && $i !~ /@sha256:/) bad=1 } END { exit bad }' Dockerfile
check "Woodpecker: buildx-Plugin mit Version und Digest" \
  grep -qE 'image: woodpeckerci/plugin-docker-buildx:[0-9]+\.[0-9]+\.[0-9]+@sha256:[0-9a-f]{64}$' .woodpecker.yml
check "Woodpecker: linux/amd64" grep -qE '^ +- linux/amd64$' .woodpecker.yml
check "Woodpecker: linux/arm64" grep -qE '^ +- linux/arm64$' .woodpecker.yml
check "Woodpecker: Push/Manual nur auf main" \
  grep -qE '^ +branch: main$' .woodpecker.yml

smoke_arch() {
  local arch="$1" image="pretix-custom-fonts:smoke-$1" machine
  case "$arch" in
    amd64) machine=x86_64 ;;
    arm64) machine=aarch64 ;;
    *) fail "unbekannte Architektur $arch"; return ;;
  esac
  echo
  echo "== linux/$arch: Build"
  if ! docker buildx build --platform "linux/$arch" --load -t "$image" .; then
    fail "linux/$arch: Build"; return
  fi
  ok "Build"

  echo "== linux/$arch: Image"
  local got
  got=$(docker image inspect --format '{{.Architecture}}' "$image")
  [ "$got" = "$arch" ] && ok "Image-Architektur $got" || fail "Image-Architektur $got statt $arch"
  # Das Etikett allein reicht nicht: die Binärdateien müssen zur Architektur passen.
  got=$(docker run --rm --platform "linux/$arch" --entrypoint python3 "$image" -c 'import platform; print(platform.machine())')
  [ "$got" = "$machine" ] && ok "Python-Binärdatei ist $got" || fail "Python-Binärdatei ist '$got' statt $machine"
  local want
  want=$(sed -n 's/^ARG PRETIX_VERSION=//p' Dockerfile)
  got=$(docker run --rm --platform "linux/$arch" --entrypoint python3 "$image" -c 'from importlib.metadata import version; print(version("pretix"))')
  [ -n "$want" ] && [ "$got" = "$want" ] && ok "pretix $got" || fail "pretix '$got', erwartet '${want:-ARG PRETIX_VERSION fehlt}'"
  check "ghostscript vorhanden" docker run --rm --platform "linux/$arch" --entrypoint gs "$image" --version
  check "apt-Listen aufgeräumt" docker run --rm --platform "linux/$arch" --entrypoint sh "$image" \
    -c 'test -z "$(find /var/lib/apt/lists -type f ! -name lock 2>/dev/null)"'
  # Braucht Netz. Rot nach längerer Zeit mit altem Build-Cache heißt: ohne Cache neu bauen.
  check "keine offenen Debian-Updates" docker run --rm --platform "linux/$arch" --user root --entrypoint sh "$image" \
    -c 'apt-get update -qq && apt-get -s upgrade | tee /dev/stderr | grep -q "^0 upgraded"'
  check "Plugin-Versionen wie in requirements.txt" docker run --rm -i --platform "linux/$arch" --entrypoint python3 \
    "$image" -c '
import sys
from importlib.metadata import version
lines = [l.strip() for l in sys.stdin if l.strip() and not l.startswith("#")]
assert lines, "requirements.txt leer"
bad = []
for l in lines:
    name, want = l.split("==")
    have = version(name)
    print(name, have)
    if have != want:
        bad.append((name, want, have))
assert not bad, bad
' < <(cat requirements.txt 2>/dev/null)

  echo "== linux/$arch: Container"
  CONTAINER="pcf-smoke-$arch-$$"
  if ! docker run -d --platform "linux/$arch" --name "$CONTAINER" \
      -e PRETIX_PRETIX_URL=http://localhost -e NUM_WORKERS=1 "$image" >/dev/null; then
    fail "Container startet nicht"; return
  fi
  local start=$SECONDS up=0
  while [ $((SECONDS - start)) -lt "$TIMEOUT" ]; do
    [ "$(docker inspect --format '{{.State.Running}}' "$CONTAINER")" = true ] || break
    if docker exec "$CONTAINER" curl -fsS -o /dev/null -H 'Host: localhost' http://127.0.0.1/control/login 2>/dev/null; then
      up=1; break
    fi
    sleep 5
  done
  if [ $up = 1 ]; then
    ok "Container läuft, /control/login antwortet mit 200 (nach $((SECONDS - start)) s)"
  else
    fail "Container antwortet nicht"; docker logs "$CONTAINER" 2>&1 | tail -40; cleanup; return
  fi

  local px=(docker exec -e AUTOMIGRATE=skip "$CONTAINER" pretix)
  check "python -m pretix check" "${px[@]}" check
  check "Migrationen vollständig angewendet" "${px[@]}" migrate --check
  check "pretix_custom_fonts: keine Modelländerungen ohne Migration" \
    "${px[@]}" makemigrations pretix_custom_fonts --check --dry-run
  "${px[@]}" showmigrations pretix_custom_fonts 2>/dev/null | sed 's/^/        /'

  local out
  out=$(docker exec -i -e AUTOMIGRATE=skip "$CONTAINER" pretix shell < scripts/smoke_e2e.py 2>&1)
  echo "$out" | grep -E '^(PLUGIN|E2E)' | sed 's/^/        /'
  if echo "$out" | grep -q '^E2E OK$'; then
    ok "Plugins geladen, Font-Upload bis register_fonts (E2E)"
  else
    fail "Plugin-/E2E-Prüfung"; echo "$out" | tail -25 | sed 's/^/        /'
  fi
  cleanup
}

for arch in "${ARCHS[@]}"; do smoke_arch "$arch"; done

echo
if [ "$FAILED" = 0 ]; then echo "SMOKE GRÜN (${ARCHS[*]})"; else echo "SMOKE ROT: $FAILED Fehler (${ARCHS[*]})"; exit 1; fi
