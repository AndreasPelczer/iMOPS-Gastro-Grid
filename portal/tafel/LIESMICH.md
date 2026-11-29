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

## Noch offen

- Die App kann `tafel.json` noch nicht selbst hochschicken. Heute wird die
  Datei von Hand abgelegt.
- Server und Browser überleben keinen Neustart (kein systemd-Dienst).
