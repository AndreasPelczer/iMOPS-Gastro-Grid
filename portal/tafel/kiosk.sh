#!/bin/bash
# Buffettafel auf den Fernseher haengen. Wird von der i3-Konfig gestartet.
#
# 🔴 Firefox, NICHT Chromium: Chromium rendert auf diesem Rechner nicht
#    (graues Fenster trotz HTTP 200, auch --headless --screenshot laeuft
#    in den Timeout). Gemessen am 29.11.2026.
export DISPLAY="${DISPLAY:-:0}"
URL="http://127.0.0.1:8088/"

# Auf den Dienst warten, hoechstens 60 s. Ohne Daten keine Tafel.
for i in $(seq 1 60); do
  curl -sf -o /dev/null "$URL" && break
  sleep 1
done

if ! curl -sf -o /dev/null "$URL"; then
  echo "$(date -Is) Tafel-Dienst antwortet nicht, Kiosk nicht gestartet." \
      >> $HOME/buffettafel/kiosk.log
  exit 1
fi

exec firefox-esr --kiosk "$URL"
