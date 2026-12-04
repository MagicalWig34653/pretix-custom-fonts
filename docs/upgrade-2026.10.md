# Upgrade pretix 2026.7 → 2026.10 (Vorbereitung, nicht umgesetzt)

Stand 2026-12-03. Das Image bleibt auf `2026.7` (Inhalt: 2026.7.6). 2026.10 wurde **nicht gebaut und nicht getestet**; die Angaben stammen aus den pretix-Release-Notes und dem Quellvergleich `v2026.7.6..v2026.10.0`.

## Vorher, unabhängig vom Upgrade

- Seit 2026.7.0 gab es Sicherheitsreleases bis 2026.7.6 (siehe unten). Dieser Stand des `Dockerfile` enthält 2026.7.6; dafür ist kein 2026.10 nötig. Ältere Builds bald ersetzen.
- Seit [2026.9.2](https://pretix.eu/about/en/blog/20261117-release-2026-9-2-pretixscan-wordpress-widget/): Wenn `trust_x_forwarded_for=on` gesetzt ist, muss der vorgelagerte Reverse-Proxy `X-Forwarded-For` **überschreiben** statt anzuhängen. Der Proxy ist hier Zoraxy: Einstellung in [zoraxy.md](zoraxy.md).

## Sicherheitsreleases

| Release | Behoben auch in | Inhalt |
|---|---|---|
| [2026.8.1](https://pretix.eu/about/en/blog/20261028-release-2026-8-1/) | 2026.7.3 | CVE-2026-101272 (LOW), -101273, -101274 (MEDIUM): Shredder-Export, Gutschein-Enumeration, OIDC |
| [2026.9.1](https://pretix.eu/about/en/blog/20261110-release-2026-9-1-adyen/) | 2026.7.4 | CVE-2026-101275 (MEDIUM, Adyen), CVE-2026-125744 (LOW, Ticket-Layout-API) |
| [2026.9.2](https://pretix.eu/about/en/blog/20261117-release-2026-9-2-pretixscan-wordpress-widget/) | 2026.7.5 | CVE-2026-127174 (LOW, geplante Exporte); pretixSCAN/Proxy/WordPress separat |
| [2026.9.3](https://pretix.eu/about/en/blog/20261120-release-2026-9-3-adyen/) | 2026.7.6 | **CVE-2026-131167 (HIGH)**, Zugriff auf fremde Käufe, dazu -131163 bis -131170 |

## Changelog-Auszug

### [2026.8.0](https://pretix.eu/about/en/blog/20260930-release-2026-8-0/) (30.09.2026)
- Altes PayPal-Plugin (seit 2022 deprecated) entfernt.
- Widget auf Vue 3 („fully compatible“), neuer Parameter `data-attendee-fix`.
- Zahlungsfrist je Verkaufskanal; Mindestlänge für Textfragen; Badge-Layout 90 x 90 mm; Ungarisch.
- Plugin-API: `contact_form_fields_overrides` kann auch Labels überschreiben.
- REST: Voucher-Suche, Check-in `simulate`, Event-Meta-Properties änderbar.
- pretixSCAN 3.5.0: neuer Kiosk-Modus, der alte soll entfallen.

### [2026.9.0](https://pretix.eu/about/en/blog/20261029-release-2026-9-0/) (29.10.2026)
- Stripe: Wero; Fehler bei Affirm/Klarna ohne Kreditkarte behoben.
- Neuer Platzhalter `{attendee_name_for_salutation}`; Massenmails an Add-on-Tickets.
- Geplante Mails laufen nicht mehr, wenn das Plugin deaktiviert ist.
- REST: Änderungen an Live-Events prüfen die Live-Kriterien erneut.

### [2026.10.0](https://pretix.eu/about/en/blog/20261130-release-2026-10-0/) (30.11.2026)
- Neuer Steuer-Rundungsmodus auf Basis der Bruttosumme; REST-Endpunkte für Gates; Stripe MB WAY.
- Rate-Limit für Kundenkonto-Logins; CSV-Formelschutz beim Wartelisten-Export.
- Produkte mit Gutscheinpflicht sind auf der Warteliste nicht mehr wählbar.
- Warnung, wenn Celery nicht mit Redis läuft.

## Breaking Changes

| Änderung | Version | Trifft dieses Repo? |
|---|---|---|
| Altes PayPal-Plugin entfernt | 2026.8 | Nicht im Code. Prüfen, ob noch Veranstaltungen die alte Integration nutzen. |
| Signal `pretix.base.signals.notification` heißt `event_notification_sent`; `register_notification_types` ist global | 2026.9 | Nein, `pretix_custom_fonts` nutzt beides nicht (nur `nav_organizer`, `register_fonts`). Fremdplugins nicht geprüft. |
| Export-Typ bestehender geplanter Exporte nicht mehr änderbar (API) | 2026.9.2 | Nur API-Clients (auch schon in 2026.7.5). |
| Stripe: Webhooks der alten „source“-API entfallen | 2026.9.3 | Auch schon in 2026.7.6. |
| `select_for_update()` ohne `of=`: Exception in Entwicklung, Warnung in Prod | 2026.10 | Nein, nicht verwendet. |
| DRF ≥ 3.18 mit `LIST_SERIALIZER_ERRORS_AS_DICT=False` | 2026.10 | Nein (keine API im Plugin). |
| **Angekündigt:** [Questionnaires-API-Änderung](https://pretix.eu/about/en/blog/20261110-questionnaires/), pretix Hosted ab 15.12.2026 | nach 2026.10 | Noch nicht Teil von 2026.10. Vor dem Release danach API-Clients prüfen. |

### Für `pretix_custom_fonts` zu beachten
- `register_fonts` bleibt ein globales Signal. `get_font_stylesheet` kennt in 2026.10 zusätzlich den Schlüssel `pdf_only`. Damit ließen sich Schriften nur für PDFs anbieten; nötig ist das nicht.
- `signals.py` und `views.py` prüfen das alte Recht `can_change_organizer_settings`. pretix übersetzt es noch (`helpers/permission_migration.py`); mittelfristig auf `organizer.settings.general:write` umstellen.

## Plattform und Abhängigkeiten
- Die Release-Notes 2026.8 bis 2026.10 nennen keine neuen Mindestversionen. Es gilt weiter (seit 2026.3): Python ≥ 3.11, PostgreSQL ≥ 14.
- Upstream-`Dockerfile` und `deployment/` sind zwischen 2026.7.6 und 2026.10.0 unverändert (weiter Python 3.13, Node 22).
- Größere Sprünge in `pyproject.toml`: Pillow 12 → 13, pypdf 6.5 → 6.21, reportlab 5.0 → 5.1, cryptography ≥ 50, DRF 3.17 → ≥ 3.18.3, django-scopes 2.1 → 2.2, python-dateutil 2.9 → 4.0. `importlib_metadata` entfällt als Abhängigkeit (Fremdplugins, die es importieren, ohne es zu deklarieren, würden brechen).

## Datenbank-Migrationen (2026.7.6 → 2026.10.0)
| Migration | Wirkung |
|---|---|
| `pretixbase.0307_devicelastseen` | neue Tabelle |
| `pretixbase.0308_checkoutsession_…` | neue Tabelle `CheckoutSession` |
| `pretixbase.0309_alter_questionanswer_…` | neue Spalten und Unique-Constraints auf `QuestionAnswer` (kann bei vielen Antworten dauern) |
| `pretixbase.0310_question_valid_string_length_min` | neue Spalte |
| `pretixbase.0311_fix_unshredded_invoices` | **Datenmigration:** schwärzt Felder in bereits „geschredderten“ Rechnungen, nicht umkehrbar |
| `paypal.0005`, `paypal2.0001` | Modell wandert zwischen Apps (nur Django-State für `0005`) |
| `sendmail.0013` | aktiviert `sendmail` für Events mit offenen geplanten Mails |

Die Datenbank lässt sich danach nicht sicher auf 2026.7 zurückdrehen: vorher Backup von Datenbank **und** `/data`.

## Plugins

| Plugin | jetzt gepinnt | neueste (03.12.2026) | deklarierte Kompatibilität der neuesten |
|---|---|---|---|
| pretix-fontpack-free | 1.11.1 | 1.11.2 | `pretix>=2026.8.0.dev0` → **erst mit dem Upgrade** |
| pretix-passbook | 1.14.1 | 1.14.2 | `>=2025.10.0.dev0` |
| pretix-zugferd | 2.6.3 | 2.7.0 | `>=2026.3.0.dev0` |
| pretix-mandatory-product | 1.3.1 | 1.3.1 | `>=3.0` |
| pretix-event-css-js | 1.0.2 | 1.0.2 | `>=2.7.0` |

## Vorgehen, wenn es soweit ist
1. Neuesten Patchstand 2026.10.x wählen, Digest holen: `docker buildx imagetools inspect pretix/standalone:2026.10`.
2. Im `Dockerfile` gemeinsam ändern: `PRETIX_VERSION`, Tag und Digest (amd64), Quell-Tag und Commit in der `ADD`-Zeile (`git ls-remote https://github.com/pretix/pretix.git 'v2026.10.*^{}'`), ggf. Python-/Node-Image.
3. `constraints-arm64.txt` neu erzeugen: `docker run --rm --platform linux/amd64 --entrypoint pip3 pretix/standalone:2026.10@sha256:… freeze`, nur die `==`-Zeilen.
4. Plugin-Versionen in `requirements.txt` anheben.
5. `scripts/smoke.sh` für beide Architekturen.
6. Mit einer Kopie der Produktivdatenbank migrieren und Dauer messen; PDF-Ticket und Rechnung mit eigener Schrift ansehen.
7. Backup, dann Deploy (Lino, siehe unten).

## Deploy: der Server zieht nichts selbst
Auch nach einem Merge auf `main` und einem grünen CI-Build läuft auf dem Server das alte Image, bis es von Hand geholt wird:
1. Backup von Datenbank und `/data`.
2. `docker pull ghcr.io/magicalwig34653/pretix-modify-custom-fonts:stable`
3. Container aus dem neuen Image neu erzeugen (bei Compose: `docker compose up -d`). Ein bloßes `restart` behält das alte Image.
4. Der Start wendet die Migrationen an, darunter `pretix_custom_fonts.0004` (`id` wird `bigint`, `font_file` ohne Schemaänderung).
