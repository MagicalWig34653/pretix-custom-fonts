# Zoraxy vor pretix: `X-Forwarded-For`

Stand 2026-12-04, aus den Quellen gelesen (pretix v2026.7.6, Zoraxy `main` e4413e2), **nicht** an einem laufenden Zoraxy ausprobiert.

## Wann das zählt
Nur wenn pretix `trust_x_forwarded_for=on` hat (`[pretix]` in `pretix.cfg` oder `PRETIX_PRETIX_TRUST_X_FORWARDED_FOR=on`). Ohne diese Einstellung liest pretix den Header nicht.

## Problem
- Zoraxy hängt die Client-Adresse an einen vom Client mitgeschickten `X-Forwarded-For` **an**.
- Das nginx im Image hängt danach die Adresse von Zoraxy an.
- pretix nimmt den **ersten** Eintrag.

Ein Client kann damit seine IP für pretix frei wählen (Rate-Limits, Protokolle).

## Einstellung in Zoraxy
HTTP Proxy → Regel für pretix bearbeiten → **Headers** → Custom Header:

| Feld | Wert |
|---|---|
| Richtung | Zoraxy » Origin |
| Modus | Add Header |
| Header Key | `X-Forwarded-For` |
| Header Value | `$remote_ip` |

Dann „Add Header Rewrite Rule“. Die Regel ersetzt den von Zoraxy gebauten Header. Nicht `$remote_addr` verwenden: anders als bei nginx enthält das in Zoraxy den Port.

Das entspricht dem pretix-Hinweis `proxy_set_header X-Forwarded-For $remote_addr;` (dort für nginx als Proxy formuliert). Am nginx im Image ist nichts zu ändern.

`X-Forwarded-Proto` und `X-Forwarded-Host` setzt Zoraxy selbst neu; dafür ist keine Regel nötig.

Steht vor Zoraxy noch ein weiterer Proxy (z. B. Cloudflare), ist `$remote_ip` dessen Adresse. Dann passt diese Regel nicht.

## Prüfen
pretix protokolliert bei dieser Anfrage (ohne Anmeldung, ändert nichts) die Client-IP, die es annimmt:
```bash
curl -s -X POST -H 'X-Forwarded-For: 203.0.113.7' -d origin=zoraxy-test https://<pretix-domain>/control/login/bad_origin
docker logs --since 1m <pretix-container> 2>&1 | grep 'unexpected origin'
```
Richtig: `IP address:` zeigt die echte Adresse des aufrufenden Rechners.
Falsch: `203.0.113.7` (Regel fehlt oder greift nicht) oder wörtlich `$remote_ip` (Zoraxy-Version ersetzt die Variable nicht).
