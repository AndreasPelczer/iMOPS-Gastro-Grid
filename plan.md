# Phase C: Schema-Versionierung + Backup/Restore — Implementierungsplan

## Ausgangslage

- TheBrain = In-Memory Key-Value Store (MUMPS-Globals: `^NAMESPACE.ID.FIELD`)
- Journal = Append-only Event Log (SwiftData: `iMOPSEvent`)
- AuditTrail = Hash-Chain Audit (SwiftData: `AuditLogEntry`)
- SyncEngine = CloudKit Multi-Device Sync
- Aktuell: **Kein Schema-Tracking, kein Backup/Restore**
- Export existiert bereits (Text/CSV/JSON via HACCPExporter), aber nur für HACCP-Reports — kein vollständiger Daten-Export/-Import

---

## Teil 1: Schema-Versionierung

### Was wird gelöst?
Wenn sich das Key-Schema ändert (z.B. `^USER.{id}.rolle` → `^USER.{id}.role`), gibt es keinen Migrationspfad. Alte Journal-Events referenzieren alte Keys. Beim Replay knallt es oder Daten gehen verloren.

### Implementierung

#### 1.1 SchemaVersion-Konstante in TheBrain
```swift
// TheBrain.swift
static let schemaVersion: Int = 1
```
- Jede Schema-Änderung = Version hochzählen
- Wird beim Boot ins RAM geschrieben: `^SYS.SCHEMA_VERSION = 1`
- Wird in jeden Backup-Export geschrieben

#### 1.2 SchemaVersion persistent speichern
```swift
// Neues Key im Journal beim ersten Boot:
// Journal Event: set("^SYS.SCHEMA_VERSION", 1)
```
- Beim App-Start: Prüfen ob `^SYS.SCHEMA_VERSION` im Journal existiert
- Falls älter als aktuelle Version → Migration starten
- Falls gleich → Normal weiter

#### 1.3 SchemaMigrator
```swift
// Neues File: Kernel/SchemaMigrator.swift
struct SchemaMigrator {
    /// Prüft ob Migration nötig und führt sie aus
    static func migrateIfNeeded(brain: TheBrain) -> MigrationResult

    /// Registrierte Migrationen (Version N → N+1)
    private static let migrations: [Int: (TheBrain) -> Void] = [
        // 1 → 2: Beispiel
        // 2: { brain in brain.renameKeys(from: "^USER.*.rolle", to: "^USER.*.role") }
    ]
}

struct MigrationResult {
    let fromVersion: Int
    let toVersion: Int
    let migrationsApplied: Int
    let success: Bool
}
```

**Ablauf beim Boot:**
```
App Start
  → Journal Replay (wie bisher)
  → SchemaMigrator.migrateIfNeeded(brain)
     → Liest ^SYS.SCHEMA_VERSION aus RAM
     → Falls < TheBrain.schemaVersion:
        → Führt Migrationen sequentiell aus (1→2, 2→3, ...)
        → Jede Migration schreibt ins Journal (audit=true)
        → Setzt ^SYS.SCHEMA_VERSION = aktuell
     → AuditTrail.log("SCHEMA_MIGRATION", ...)
  → validateBootState() (wie bisher)
```

#### 1.4 Integration in Boot-Flow
- `iMOPSGastroGridApp.init()`: Nach `rebuildFromJournal()`, vor `validateBootState()`
- Kein neues SwiftData-Model nötig — Version lebt im Kernel selbst (`^SYS.SCHEMA_VERSION`)

---

## Teil 2: Backup/Restore

### Was wird gelöst?
Kein vollständiger Daten-Export/-Import. Wenn das Gerät kaputt geht oder ein neues Gerät eingerichtet wird, sind alle Daten weg (ausser CloudKit-Sync aktiv ist).

### Implementierung

#### 2.1 Backup-Format (JSON)
```json
{
  "format": "iMOPS-Backup",
  "formatVersion": 1,
  "schemaVersion": 1,
  "iMOPSVersion": "1.5.0 (42)",
  "createdAt": "2026-02-11T14:30:00Z",
  "deviceId": "device-uuid",

  "journal": {
    "eventCount": 487,
    "events": [
      {
        "id": "uuid",
        "ts": "2026-02-11T14:30:00Z",
        "type": "set",
        "path": "^TASK.uuid-1.STATUS",
        "value": "S:OPEN",
        "userId": "emp-uuid",
        "deviceId": "device-uuid",
        "sequenceNumber": 42
      }
    ]
  },

  "audit": {
    "entryCount": 523,
    "entries": [
      {
        "id": "uuid",
        "timestamp": "2026-02-11T14:30:00Z",
        "action": "SET",
        "key": "^TASK.uuid-1.STATUS",
        "userId": "emp-uuid",
        "chainHash": "abc123...",
        "prevHash": "def456..."
      }
    ]
  },

  "checksum": "sha256-of-journal+audit-content"
}
```

#### 2.2 BackupManager
```swift
// Neues File: Services/BackupManager.swift
final class BackupManager {

    /// Erstellt ein vollständiges Backup als JSON-Data
    static func createBackup(
        journal: Journal,
        auditTrail: AuditTrail,
        brain: TheBrain
    ) -> BackupResult

    /// Validiert ein Backup ohne es zu importieren
    static func validateBackup(data: Data) -> BackupValidation

    /// Stellt ein Backup wieder her (DESTRUKTIV — überschreibt alles)
    static func restoreBackup(
        data: Data,
        journal: Journal,
        auditTrail: AuditTrail,
        brain: TheBrain
    ) -> RestoreResult
}

struct BackupResult {
    let data: Data           // JSON
    let checksum: String     // SHA-256
    let eventCount: Int
    let auditCount: Int
    let success: Bool
    let error: String?
}

struct BackupValidation {
    let isValid: Bool
    let formatVersion: Int
    let schemaVersion: Int
    let eventCount: Int
    let auditCount: Int
    let checksumMatch: Bool
    let error: String?
}

struct RestoreResult {
    let success: Bool
    let eventsRestored: Int
    let auditEntriesRestored: Int
    let error: String?
}
```

#### 2.3 Backup-Erstellung (Export)
```
createBackup()
  → journal.fetchAll() → encode als JSON
  → auditTrail.fetchAllEntries() → encode als JSON
  → Checksum über journal+audit Content berechnen
  → Metadata anhängen (Version, Schema, Timestamp)
  → AuditTrail.log("BACKUP_CREATED", ...)
  → Return BackupResult mit JSON-Data
```

#### 2.4 Backup-Wiederherstellung (Import)
```
restoreBackup(data)
  → JSON parsen
  → validateBackup(): Format, Checksum, Schema-Version prüfen
  → Schema-Kompatibilität:
     Falls backup.schemaVersion > current → ABBRUCH ("App updaten")
     Falls backup.schemaVersion < current → Restore + dann SchemaMigrator
     Falls gleich → Direkt restore
  → WARNUNG: Bestehende Daten werden überschrieben!
  → Journal leeren (alle Events löschen)
  → AuditTrail leeren (alle Entries löschen)
  → Events einfügen (Sequence-Nummern beibehalten)
  → Audit-Entries einfügen (Hash-Chain beibehalten)
  → TheBrain.rebuildFromJournal() → RAM neu aufbauen
  → SchemaMigrator.migrateIfNeeded() falls nötig
  → AuditTrail.log("BACKUP_RESTORED", ...)
  → Return RestoreResult
```

#### 2.5 UI: Backup/Restore in Settings
```
SettingsView.swift — Neue Sektion "Datensicherung"
├── "Backup erstellen" Button
│   → BackupManager.createBackup()
│   → ShareSheet (AirDrop, Files, Mail, ...)
│   → Anzeige: Letzes Backup Datum + Event-Count
│
├── "Backup wiederherstellen" Button
│   → File-Picker (.json)
│   → BackupManager.validateBackup() → Vorschau anzeigen
│   → Bestätigungs-Dialog: "⚠️ Alle aktuellen Daten werden ersetzt!"
│   → BackupManager.restoreBackup()
│   → Neustart-Hinweis
│
└── Info-Text: "Backups enthalten alle Ereignisse und Prüfprotokolle."
```

---

## Reihenfolge der Umsetzung

| # | Task | File(s) | Abhängigkeiten |
|---|------|---------|----------------|
| 1 | SchemaVersion-Konstante + Boot-Check | `TheBrain.swift` | — |
| 2 | SchemaMigrator | `Kernel/SchemaMigrator.swift` (neu) | #1 |
| 3 | SchemaMigrator in Boot-Flow integrieren | `iMOPSGastroGridApp.swift` | #2 |
| 4 | BackupManager: createBackup | `Services/BackupManager.swift` (neu) | #1 |
| 5 | BackupManager: validateBackup | `Services/BackupManager.swift` | #4 |
| 6 | BackupManager: restoreBackup | `Services/BackupManager.swift` | #5, #2 |
| 7 | Settings-UI: Backup/Restore Sektion | `UI/Views/SettingsView.swift` | #4, #6 |
| 8 | PRODUKT-REIFE.md aktualisieren | `PRODUKT-REIFE.md` | #7 |

---

## Was NICHT gemacht wird
- Kein inkrementelles Backup (zu komplex, Vollbackup reicht erstmal)
- Kein automatisches Backup (manuell via Settings ist genug)
- Kein verschlüsseltes Backup (Filesystem-Encryption reicht)
- Keine CloudKit-basierte Backup-Lösung (dafür gibt es SyncEngine)
