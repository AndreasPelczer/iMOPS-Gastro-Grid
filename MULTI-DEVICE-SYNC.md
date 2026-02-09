# Multi-Device Sync — iMOPS Gastro-Grid

## Phase 10: Mehrspieler-Modus

Stand: 2026-02-09
Autor: Claude + Andreas Pelczer

---

## 1. Warum ist iMOPS perfekt vorbereitet?

Die meisten Apps muessen fuer Multi-Device komplett umgebaut werden.
iMOPS nicht. Warum? Weil wir Event Sourcing haben.

### Was wir schon haben:

```
TheBrain.set("^TASK.001.STATUS", "completed")
    ↓
Journal.append(iMOPSEvent)     ← Jede Aenderung wird als Event gespeichert
    ↓
SwiftData (SQLite lokal)       ← Persistiert auf dem Geraet
    ↓
rebuildFromJournal()           ← Zustand wird aus Events rekonstruiert
```

### Der Trick:

Statt den **Zustand** zu synchronisieren (was ist der aktuelle Wert?),
synchronisieren wir die **Events** (was ist passiert?).

Jedes Geraet hat das gleiche Journal → Jedes Geraet hat den gleichen Zustand.

Das ist wie ein Kassenbuch: Wenn alle Filialen das gleiche Kassenbuch haben,
haben alle den gleichen Kontostand. Wir synchronisieren nicht den Kontostand,
wir synchronisieren die Buchungen.

---

## 2. Das Problem: Zwei Koeche, ein Topf

### Szenario:
```
iPad A (Dispatcher):  "Aufgabe 001 → an Harry zuweisen"
iPad B (Harry):       "Aufgabe 001 → als blockiert melden"

Beide aendern ^ZUORDNUNG.001.HARRY.status gleichzeitig.
iPad A schreibt: "zugewiesen"
iPad B schreibt: "blockiert"
```

Wer gewinnt? Das ist die Kernfrage von Multi-Device Sync.

### Drei Loesungsansaetze:

| Ansatz | Wie | Pro | Contra |
|--------|-----|-----|--------|
| **Last-Write-Wins** | Spaeterer Timestamp gewinnt | Einfach, deterministisch | Aenderungen gehen verloren |
| **CRDT** | Mathematisch konfliktfrei | Kein Datenverlust | Komplex, nicht fuer alles geeignet |
| **Manuell** | Mensch entscheidet | Am fairsten | Blockiert Workflow |

**Unsere Wahl: Last-Write-Wins + Audit-Log**

Warum? In der Kueche zaehlt Geschwindigkeit. Wenn der Dispatcher und Harry
gleichzeitig etwas aendern, hat der spaetere Befehl Vorrang — aber wir
loggen den Konflikt im AuditTrail, damit nichts verloren geht.

---

## 3. Die Architektur

### Vorher (Single-Device):
```
┌─────────────┐
│   iPad A     │
│  TheBrain    │
│  Journal     │ ← Lokale SQLite
│  AuditTrail  │
└─────────────┘
```

### Nachher (Multi-Device):
```
┌─────────────┐         ┌──────────────┐         ┌─────────────┐
│   iPad A     │         │   CloudKit    │         │   iPad B     │
│  TheBrain    │◄───────►│  (iCloud)     │◄───────►│  TheBrain    │
│  Journal     │  Push/  │              │  Push/  │  Journal     │
│  SyncManager │  Pull   │  CKDatabase  │  Pull   │  SyncManager │
│  AuditTrail  │         │  (Events)    │         │  AuditTrail  │
└─────────────┘         └──────────────┘         └─────────────┘
```

### Was ist CloudKit?

CloudKit ist Apples kostenlose Cloud-Datenbank fuer iOS Apps.
- Jeder Apple-Nutzer hat automatisch iCloud
- Keine Server-Kosten (Apple zahlt)
- Funktioniert offline (syncen wenn wieder online)
- Push-Notifications bei Aenderungen
- Verschluesselt
- DSGVO-konform (Daten in EU falls EU-Account)

Wir nutzen CloudKit als **Transport-Layer**. Die Intelligenz bleibt in TheBrain.

---

## 4. Der SyncManager — Herzstueck

### Aufgaben:
1. **Upload**: Neue lokale Events zu CloudKit hochladen
2. **Download**: Neue Remote-Events von CloudKit holen
3. **Merge**: Remote-Events in lokales Journal einfuegen
4. **Rebuild**: TheBrain aus dem gemergten Journal neu aufbauen
5. **Konflikt-Log**: Konflikte erkennen und im AuditTrail festhalten

### Event-Lebenszyklus (Multi-Device):

```
iPad A:                          CloudKit:                      iPad B:

1. Dispatcher setzt Status
   TheBrain.set()
   Journal.append(Event#5)
   SyncManager.upload(Event#5)  → CKRecord erstellt
                                  Push-Notification ──────────→ 2. iPad B wird benachrichtigt
                                                                   SyncManager.download()
                                                               ← CKRecord geholt
                                                                   Journal.insertRemote(Event#5)
                                                                   TheBrain.applyRemoteEvent()
                                                                   Harry sieht die Aenderung
```

### Wie erkennen wir "neu"?

Jedes Event hat schon:
- `id: UUID` — weltweit einzigartig
- `deviceId: String` — welches Geraet
- `ts: Date` — wann

Wir fuegen hinzu:
- `syncStatus: SyncStatus` — .pending / .uploaded / .fromRemote
- `lamportClock: Int` — logische Uhr fuer Reihenfolge

### Was ist ein Lamport-Clock?

Ein einfacher Zaehler der Kausalitaet sicherstellt:

```
iPad A: Lamport = 1 → Event "Aufgabe erstellen"
iPad A: Lamport = 2 → Event "Harry zuweisen"
iPad B empfaengt Event mit Lamport=2 → setzt eigenen Lamport auf max(eigener, 2) + 1 = 3
iPad B: Lamport = 3 → Event "Status: gestartet"
```

Damit ist klar: Event 3 kam NACH Event 2, egal was die Uhren sagen.
Lamport-Clocks loesen das Clock-Skew Problem (unterschiedliche Geraete-Uhren).

---

## 5. CloudKit-Datenmodell

### CKRecord fuer iMOPSEvent:

```
Record Type: "iMOPSEvent"
┌──────────────────────────────────────────────┐
│ Field             │ Typ        │ Beispiel    │
├──────────────────────────────────────────────┤
│ eventID           │ String     │ UUID        │
│ eventType         │ String     │ "set"       │
│ path              │ String     │ "^TASK.001" │
│ value             │ String?    │ "S:done"    │
│ userId            │ String     │ "HARRY"     │
│ deviceId          │ String     │ "iPad-A"    │
│ timestamp         │ Date       │ 2026-02-09  │
│ sequenceNumber    │ Int        │ 42          │
│ lamportClock      │ Int        │ 15          │
└──────────────────────────────────────────────┘

Zone: "iMOPS-Journal" (Custom Zone fuer atomare Commits)
```

### Warum Custom Zone?

CloudKit hat zwei Bereiche:
- **Default Zone**: Einfach, aber keine atomaren Writes
- **Custom Zone**: Unterstuetzt atomare Writes + Change Tokens

Wir nutzen eine Custom Zone ("iMOPS-Journal"), weil:
1. Wir mehrere Events auf einmal hochladen wollen (Batch)
2. Wir einen "Change Token" bekommen (= Lesezeichen: "ab hier sind neue Events")
3. Wir Subscriptions fuer Push-Notifications nutzen koennen

---

## 6. Konflikterkennung

### Wann entsteht ein Konflikt?

Wenn zwei Events:
1. Den **gleichen Pfad** aendern (z.B. `^ZUORDNUNG.001.HARRY.status`)
2. **Gleichzeitig** entstehen (keines kennt das andere)
3. **Unterschiedliche Werte** setzen

### Erkennung:

```swift
// Beim Merge: Pruefen ob Remote-Event einen lokalen Pfad aendert,
// der seit dem letzten Sync AUCH lokal geaendert wurde.

if localEvent.path == remoteEvent.path
   && localEvent.ts > lastSyncTime
   && remoteEvent.ts > lastSyncTime
   && localEvent.value != remoteEvent.value {
    // KONFLIKT!
}
```

### Aufloesung: Last-Write-Wins

```
Lokales Event:  ^STATUS = "zugewiesen"  (ts: 14:00:01)
Remote Event:   ^STATUS = "blockiert"   (ts: 14:00:02)
                                              ↑ spaeter
Ergebnis: "blockiert" gewinnt.
Aber: Beide Events bleiben im Journal (Audit-Pflicht!)
AuditTrail: "CONFLICT_RESOLVED: zugewiesen → blockiert (LWW)"
```

---

## 7. Offline-Verhalten

### Szenario: iPad B hat kein WLAN

```
14:00  iPad A: Aufgabe zuweisen       → Upload zu CloudKit ✅
14:05  iPad B: Aufgabe starten        → Upload FEHLGESCHLAGEN (offline)
                                         SyncManager merkt: Event#7 = .pending
14:30  iPad B: WLAN wieder da
                                         SyncManager: Upload Event#7 ✅
                                         SyncManager: Download neue Events ✅
                                         Journal-Merge + Rebuild
```

Das Journal ist die Wahrheit. Offline-Events werden lokal gespeichert
und hochgeladen sobald Netz da ist. Kein Datenverlust.

---

## 8. Sicherheit

### Wer darf synchronisieren?

CloudKit laeuft ueber die Apple-ID des Geraete-Besitzers.
Fuer ein Team-Setup (mehrere iPads, ein Account) gibt es zwei Optionen:

| Option | Setup | Pro | Contra |
|--------|-------|-----|--------|
| **Shared Apple-ID** | Alle iPads gleiche Apple-ID | Einfach | Nicht ideal fuer grosse Teams |
| **CloudKit Sharing** | Owner teilt Zone mit Team | Sauber getrennt | Komplexer Setup |

Fuer den Start: **Shared Apple-ID** (alle Kuechengeraete unter einem Account).
Spaeter: CloudKit Sharing fuer professionelles Deployment.

### HACCP-Konformitaet

Der AuditTrail bleibt lokal + hash-chained. Remote-Events werden beim
Empfang ebenfalls in den lokalen AuditTrail geschrieben:

```
AuditTrail.log(
    action: "REMOTE_EVENT_APPLIED",
    details: "Event von iPad-A: ^TASK.001.STATUS = completed",
    deviceId: "iPad-B",         // Empfaenger
    result: "OK"
)
```

---

## 9. Implementierungs-Reihenfolge

### Phase 10A: Fundament
- [ ] `SyncManager.swift` erstellen
- [ ] CloudKit Container einrichten (Xcode Capabilities)
- [ ] CKRecord-Mapping fuer iMOPSEvent
- [ ] Lamport-Clock in iMOPSEvent einfuegen

### Phase 10B: Upload
- [ ] Lokale Events nach CloudKit hochladen
- [ ] Batch-Upload (mehrere Events auf einmal)
- [ ] Retry-Logik bei Netzwerkfehlern
- [ ] syncStatus-Tracking (.pending → .uploaded)

### Phase 10C: Download
- [ ] CKFetchRecordZoneChangesOperation (Change Token)
- [ ] Remote-Events in lokales Journal einfuegen
- [ ] TheBrain Rebuild nach Download
- [ ] Push-Notification Subscription

### Phase 10D: Konflikte
- [ ] Konflikterkennung (gleicher Pfad, verschiedene Werte)
- [ ] Last-Write-Wins Aufloesung
- [ ] AuditTrail-Logging fuer Konflikte
- [ ] UI-Hinweis bei Konflikten (optional)

### Phase 10E: Test
- [ ] Zwei Simulator-Instanzen
- [ ] Offline → Online Szenario
- [ ] Gleichzeitige Aenderung testen
- [ ] Performance bei vielen Events messen

---

## 10. Glossar

| Begriff | Erklaerung |
|---------|------------|
| **Event Sourcing** | Zustand wird aus einer Liste von Events berechnet, nicht direkt gespeichert |
| **CloudKit** | Apples kostenlose Cloud-Datenbank (Teil von iCloud) |
| **CKRecord** | Ein Datensatz in CloudKit (wie eine Zeile in einer Tabelle) |
| **CKDatabase** | Die Datenbank in CloudKit (private/shared/public) |
| **Custom Zone** | Ein isolierter Bereich in CloudKit mit erweiterten Features |
| **Change Token** | Ein Lesezeichen das sagt "ab hier sind neue Daten" |
| **Lamport-Clock** | Ein logischer Zaehler der Kausalitaet zwischen Events sicherstellt |
| **Last-Write-Wins** | Konfliktstrategie: Der spaetere Timestamp gewinnt |
| **CRDT** | Conflict-free Replicated Data Type — mathematisch konfliktfreie Datenstruktur |
| **Vector Clock** | Erweiterte Lamport-Clock die pro Geraet zaehlt |
| **Idempotenz** | Eine Operation kann mehrfach ausgefuehrt werden ohne Seiteneffekte |
| **Push Subscription** | CloudKit informiert das Geraet wenn neue Daten da sind |

---

## 11. Fuer das Spiel (Mehrspieler-Modus)

Die gleiche Architektur funktioniert fuer ein Multiplayer-Game:

| Gastro-Grid | Spiel |
|-------------|-------|
| Dispatcher weist Aufgabe zu | Spielleiter gibt Quest |
| Mitarbeiter startet Aufgabe | Spieler startet Quest |
| Status: blockiert | Spieler braucht Hilfe |
| AuditTrail | Spielprotokoll |
| TheBrain | Game State |
| Journal-Events | Spielzuege |
| CloudKit Sync | Multiplayer-Netzwerk |

Event Sourcing ist die Standard-Architektur fuer Multiplayer-Games.
Jeder Spielzug ist ein Event. Alle Spieler haben das gleiche Journal.
Konflikte werden ueber Lamport-Clocks aufgeloest.

Das was wir heute bauen, ist 1:1 uebertragbar.

---

## 12. Wichtige Dateien

| Datei | Rolle |
|-------|-------|
| `EventSourcing/Journal.swift` | Event-Persistenz (lokal) |
| `EventSourcing/iMOPSEvent.swift` | Event-Datenmodell |
| `EventSourcing/ValueCoder.swift` | Typ-Serialisierung |
| `Kernel/TheBrain.swift` | State-Engine + Replay |
| `Security/AuditTrail.swift` | Hash-Chain Audit |
| **NEU: `Sync/SyncManager.swift`** | CloudKit Upload/Download |
| **NEU: `Sync/ConflictResolver.swift`** | Konflikterkennung + LWW |
| **NEU: `Sync/LamportClock.swift`** | Logische Uhr |
