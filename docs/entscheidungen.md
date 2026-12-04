# Entscheidungen

Kurze ADRs: Datum, Entscheidung, Grund. Vor Änderungen lesen.

| Datum | Entscheidung | Grund |
|---|---|---|
| 2026-12-03 | Basis-Image und PyPI-Plugins fest gepinnt; arm64 wird aus dem pretix-Quellstand gebaut. | `pretix/standalone` gibt es nur für amd64; Builds sollen wiederholbar sein. |
| 2026-12-03 | Die CI baut und veröffentlicht nur `main` und Tags. | Vorher überschrieb jeder Branch-Push `:latest`/`:stable`. |
| 2026-12-04 | Der Server zieht neue Images nicht selbst; Deploy ist immer ein manueller Pull durch Lino. | Aussage Lino. Ein Merge ändert den laufenden Server nicht. |
| 2026-12-04 | Das `Dockerfile` führt `apt-get upgrade` aus. | Lino: schließt Debian-Funde, die dem amd64-Basis-Image fehlen. Preis: Debian-Pakete sind nicht mehr durch den Digest allein festgelegt. |
| 2026-12-04 | `CustomFont.id` wird `BigAutoField` (Migration 0004), statt `AutoField` in der App festzuschreiben. | Lino: Migration nachziehen. Entspricht pretix' `DEFAULT_AUTO_FIELD`; die Tabelle ist klein. |
| 2026-12-04 | Reverse-Proxy ist Zoraxy. Er überschreibt `X-Forwarded-For` per Header-Regel mit `$remote_ip`; das nginx im Image bleibt wie bei pretix. | Zoraxy hängt an mitgeschickte Werte an, pretix liest den ersten Eintrag. Siehe [zoraxy.md](zoraxy.md). |
