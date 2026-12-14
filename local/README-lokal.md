# Lokales XWiki (Proof of Concept)

Dieses Verzeichnis startet XWiki lokal auf deinem Rechner per Docker Compose. Es nutzt die offiziellen XWiki-Images, die auch dieser Fork baut, also musst du nichts selbst bauen.

| Container | Image | Aufgabe |
| --- | --- | --- |
| `xwiki-web` | `xwiki:18.10-postgres-tomcat` | XWiki inkl. LibreOffice für Office-Import |
| `xwiki-db` | `postgres:18` | Datenbank |
| `xwiki-chrome` | `chromedp/headless-shell` | Headless Chrome für den PDF-Export |

Alle Images gibt es für Intel und Apple Silicon.

## Voraussetzungen

- Docker Desktop für Mac, mit mindestens 4 GB Arbeitsspeicher für Docker (Einstellungen → Resources).
- Internetzugang beim ersten Start, damit XWiki seine Grundausstattung (Flavor) und Extensions laden kann.

## Erster Start

```bash
cd local
cp .env.example .env
# In .env mindestens DB_PASSWORD ändern
docker compose up -d
```

Der erste Start dauert ein paar Minuten. Danach im Browser <http://localhost:8080> öffnen.

### Ersteinrichtung im Browser

1. Der Assistent fragt nach einem **Admin-Konto**. Lege es an und notiere dir das Passwort.
2. Bei **Flavor** wählst du *XWiki Standard Flavor* und installierst ihn. Das dauert ein paar Minuten.
3. Assistent abschließen.

### PDF-Export auf den Chrome-Container umstellen

Einmal nach der Ersteinrichtung ausführen:

```bash
./configure-pdf-export.sh
```

Das Skript trägt die Chrome-Verbindung in die `xwiki.properties` im Daten-Volume ein und startet XWiki neu. Die Einstellung bleibt auch nach `docker compose down` oder einem Update erhalten.

Test: Eine Seite öffnen, oben rechts *⋮ → Exportieren → PDF*. Wenn der Export hängt, steht der Grund in `docker compose logs web`.

## Extensions installieren

Über *Administration → Extensions* (Extension Manager), jeweils nach Namen suchen und installieren:

| Extension | Wofür |
| --- | --- |
| Publication Workflow Application | Status Draft → Moderation → Published, Rollen Ersteller/Moderator/Publisher |
| Markdown Syntax | Seiten in Markdown schreiben (Syntax `markdown/1.2`) |
| LLM Application | KI-Chat über den Bembelbot |

Alle drei sind kostenlos (LGPL). Keine *Pro*-Apps installieren, die sind lizenzpflichtig.

### Markdown als Standard

*Administration → Editing → Editing*: als Standardsyntax `Markdown 1.2` wählen. Wer lieber im Quelltext schreibt, stellt im eigenen Profil unter *Preferences* den Editor auf *Wiki*.

### Bembelbot anbinden

In der Administration den Bereich der LLM Application öffnen und einen neuen Server für eine OpenAI-kompatible API anlegen. Die genaue Bezeichnung der Felder kann je nach Version leicht abweichen.

- **URL:** Basis-URL der Bembelbot-API, also der Teil vor `/chat/completions` (z. B. `http://bembelbot.intern:8000/v1`).
- **Token:** der API-Key.
- Dann ein Modell anlegen und unter *Groups* die Gruppe eintragen, die die KI nutzen darf. Ohne Gruppe kann niemand das Modell nutzen.

Läuft Bembelbot auf deinem Mac selbst (nicht in Docker), ist die URL aus dem Container heraus `http://host.docker.internal:<port>/...`, nicht `localhost`.

Die KI-Suche über Wiki-Inhalte (RAG) bleibt erst einmal aus, bis klar ist, ob Bembelbot Embeddings anbietet.

## Alltag

```bash
docker compose stop        # anhalten, Daten bleiben
docker compose start       # wieder starten
docker compose logs -f web # Logs ansehen
docker compose down        # Container entfernen, Daten bleiben in den Volumes
```

Die Daten liegen in zwei Docker-Volumes: `xwiki-lokal_xwiki-data` (Anhänge, Konfiguration, Extensions) und `xwiki-lokal_postgres-data` (Datenbank). `docker compose down -v` löscht beide endgültig.

## Backup

```bash
# Datenbank
docker compose exec -T db pg_dump -U xwiki xwiki > backup-db-$(date +%F).sql

# XWiki-Daten (bei laufendem XWiki besser vorher "docker compose stop web")
docker run --rm -v xwiki-lokal_xwiki-data:/data -v "$PWD":/backup alpine \
  tar czf /backup/backup-xwiki-data-$(date +%F).tar.gz -C /data .
```

Beides gehört zusammen: Datenbank und Daten-Volume immer vom selben Zeitpunkt sichern.

## Version wechseln

In `.env` `XWIKI_VERSION` ändern (z. B. auf `17.10`), dann `docker compose pull && docker compose up -d`. Ein Downgrade auf eine ältere Version geht mit bestehenden Daten nicht, nur ein Upgrade.

## Bekannte Punkte

- **Schriften im PDF:** Der Chrome-Container hat nur DejaVu-Schriften. Eigene Schriften für die PDF-Templates bindest du per `@font-face` im Template-CSS ein.
- **Subnetz:** Das Docker-Netz nutzt `172.30.50.0/24`, weil Chrome eine feste IP braucht. Wenn das mit eurem VPN kollidiert, `XWIKI_SUBNET` und `CHROME_IP` in `.env` ändern und `./configure-pdf-export.sh` erneut ausführen.
- **Hostname:** Chrome ruft XWiki über `xwiki-web` auf, nicht über `web`. Für `web` erzwingt Chrome https, und der Export schlägt fehl.
