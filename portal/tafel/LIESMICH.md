# Buffettafel — der Bildschirm am Buffet

Stufe 0 des Buffet-Segments. Kein E-Paper, keine Anschaffung: eine Seite,
die auf jedem Fernseher mit Browser laufen kann.

## Woher die Daten kommen

`tafel.json` wird von `BuffettafelBauer` (Kernel) aus einer fertigen
`AushangMatrix` gebaut — also aus denselben abgezeichneten Aufroll-
Ergebnissen wie das Einzelblatt und die Papier-Matrix. **Die Tafel ist
eine Ansicht, keine zweite Wahrheit.** Sie darf nie mehr behaupten als
das Einzelblatt nach § 4 Abs. 4 LMIDV.

## Was die Seite von selbst tut

- Holt `tafel.json` jede Minute neu und prüft die Formatversion.
- **Merkt, dass sie alt ist:** ist der Stand älter als 10 Stunden, legt
  sich ein roter Balken darüber (`?stunden=6` stellt das um). Ein Schirm
  zeigt sein letztes Bild weiter, auch wenn niemand mehr Daten schickt.
- **Meldet Verbindungsausfall oben**, nicht im Protokoll.
- Läuft sanft weiter, wenn mehr Gerichte da sind als Platz.
- Ein Gericht ohne Freigabe bekommt **keine leere Allergenliste**, sondern
  einen Satz. Eine leere Liste hieße „enthält keines der 14".

## Starten

```sh
./starten.sh            # Server auf 127.0.0.1:8088 + Firefox im Kiosk
PORT=9000 ./starten.sh  # anderer Port
```

## 🔴 Falle: Chromium kann auf dem Anzeigerechner blind sein

Chromium startet dort, holt Seite und Daten (HTTP 200 im Server-Log) und
zeigt trotzdem nur ein graues Fenster. `chromium --headless --screenshot`
läuft in den Timeout. **Firefox tut es auf Anhieb.** Nicht wieder eine
halbe Stunde in Chromium-Schalter stecken.

Zweite Falle: `scrot` fotografiert das X-Grundfenster. Bei Chromium kam
deshalb auch im Foto nur Grau — das sah nach einem Aufnahmefehler aus,
war aber der echte Bildschirm. Im Zweifel einen Menschen hinschauen lassen.

## Autostart (eingerichtet am 29.11.2026 auf dem Anzeigerechner)

Zwei Teile, weil sie zu verschiedenen Zeitpunkten starten müssen.

**1. Der Server** — `buffettafel.service` als *Benutzer*-Dienst:

```sh
mkdir -p ~/.config/systemd/user
cp buffettafel.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now buffettafel.service
sudo loginctl enable-linger $USER   # startet beim Booten OHNE Anmeldung
```

`Linger` ist der entscheidende Teil: ohne ihn startet ein Benutzerdienst
erst bei der Anmeldung. Der Dienst hört nur auf `127.0.0.1`.

**2. Der Browser** — gehört in die Startkonfiguration der Oberfläche.
Auf diesem Rechner läuft **i3**, nicht XFCE, darum greift
`~/.config/autostart` nicht. In `~/.config/i3/config`:

```
exec_always --no-startup-id xrandr \
    --output HDMI-1 --mode 1280x720 --pos 0x0 --primary \
    --output HDMI-2 --mode 1920x1080 --rate 60 --right-of HDMI-1

workspace 1 output HDMI-1
workspace 2 output HDMI-2
assign [class="^firefox-esr$"] 1
assign [class="^Kodi$"] 2

exec --no-startup-id $HOME/buffettafel/kiosk.sh
```

Vorher lagen beide Ausgänge auf `+0+0` und zeigten dieselben Pixel —
Tafel und Kodi hätten sich um den Platz gestritten. Jetzt steht die
Tafel auf dem Fernseher, Kodi auf dem Monitor.

`assign` wirkt nur auf **neue** Fenster. Beim Umstellen die vorhandenen
einmal von Hand umziehen:
`i3-msg '[class="^Kodi$"] move container to workspace 2'`

Sicherung der alten Konfiguration liegt als
`~/.config/i3/config.backup_20261129_vor_buffettafel`.

## Noch offen

- Die App kann `tafel.json` noch nicht selbst hochschicken. Heute wird die
  Datei von Hand abgelegt.
- Der Neustart ist noch nicht praktisch nachgewiesen — eingerichtet und
  geprüft (`enable`, `Linger=yes`), aber noch nicht einmal durchgebootet.
