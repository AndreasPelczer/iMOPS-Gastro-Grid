#!/bin/bash
# Buffettafel auf einem Anzeigerechner starten (29.11.2026).
#
# Erwartet index.html und tafel.json im selben Ordner wie dieses Skript.
# Startet einen Server, der NUR auf 127.0.0.1 hoert, und einen Browser
# im Kiosk davor.
#
# 🔴 Auf unserem Anzeigerechner rendert Chromium nicht -- weisses/graues
#    Fenster, und auch `chromium --headless --screenshot` laeuft in den
#    Timeout. Firefox tut es auf Anhieb. Darum ist Firefox hier die
#    erste Wahl; Chromium nur als Rueckfall auf anderen Rechnern.
set -euo pipefail

ORDNER="$(cd "$(dirname "$0")" && pwd)"
PORT="${PORT:-8088}"
ANZEIGE="${DISPLAY:-:0}"

cd "$ORDNER"

if ! curl -sf -o /dev/null "http://127.0.0.1:$PORT/index.html" 2>/dev/null; then
  echo "Server auf $PORT starten …"
  setsid nohup python3 -m http.server "$PORT" --bind 127.0.0.1 \
      > "$ORDNER/server.log" 2>&1 < /dev/null &
  disown
  sleep 2
fi
curl -sf -o /dev/null -w "Seite: HTTP %{http_code}\n" "http://127.0.0.1:$PORT/index.html"
curl -sf -o /dev/null -w "Daten: HTTP %{http_code}\n" "http://127.0.0.1:$PORT/tafel.json"

export DISPLAY="$ANZEIGE"
if command -v firefox-esr > /dev/null; then
  BROWSER=firefox-esr
elif command -v firefox > /dev/null; then
  BROWSER=firefox
else
  echo "Kein Firefox gefunden. Chromium ist auf manchen Rechnern blind -- siehe Kopf." >&2
  exit 1
fi
setsid nohup "$BROWSER" --kiosk "http://127.0.0.1:$PORT/" \
    > /tmp/tafel-browser.log 2>&1 < /dev/null &
disown
echo "$BROWSER im Kiosk auf $ANZEIGE gestartet. Beenden: Alt+F4."
