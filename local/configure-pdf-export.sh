#!/usr/bin/env bash
# Stellt den PDF-Export auf den Chrome-Container um (serverseitiger Export).
# Einmal nach dem ersten Start ausführen, wenn die Ersteinrichtung im Browser fertig ist.
# Die Einstellungen landen in der xwiki.properties im Daten-Volume und überleben Neustarts und Image-Updates.
# Kann gefahrlos mehrfach ausgeführt werden.
set -euo pipefail
cd "$(dirname "$0")"

PROPS=/usr/local/xwiki/data/xwiki.properties
CHROME_IP=$(grep -E '^CHROME_IP=' .env | cut -d= -f2)
: "${CHROME_IP:?CHROME_IP fehlt in .env}"

# Beim ersten Aufruf die aktuelle xwiki.properties ins Daten-Volume kopieren. Von dort spielt das Start-Skript des
# Images sie bei jedem Start (auch nach "docker compose down" oder einem Image-Update) zurück.
docker compose exec -T web bash -c "test -f '$PROPS' || cp /usr/local/tomcat/webapps/ROOT/WEB-INF/xwiki.properties '$PROPS'"

set_prop() {
  local key="$1" value="$2"
  # Vorhandene (auch auskommentierte) Zeile ersetzen, sonst anhängen.
  docker compose exec -T web bash -c "
    if grep -qE '^#? ?${key} ?=' '$PROPS'; then
      sed -i -E 's~^#? ?${key} ?=.*~${key}=${value}~' '$PROPS'
    else
      echo '${key}=${value}' >> '$PROPS'
    fi"
  echo "  ${key}=${value}"
}

echo "Setze PDF-Export-Konfiguration:"
set_prop export.pdf.serverSide true
set_prop export.pdf.chromeHost "$CHROME_IP"
set_prop export.pdf.chromeRemoteDebuggingPort 9222
# Chrome erreicht XWiki über den Containernamen. Nicht "web" verwenden: Chrome erzwingt dafür https.
set_prop export.pdf.xwikiURI //xwiki-web:8080

echo "Starte XWiki neu ..."
docker compose restart web
echo "Fertig. XWiki braucht etwa eine Minute, bis es wieder erreichbar ist."
