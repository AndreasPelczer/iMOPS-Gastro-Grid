# iMOPS-Gastro-Grid – Projektstruktur

Zusammenführung von `iMOPS-Haccp` + `test25B`

## Ordner und Herkunft

| Ordner | Inhalt | Quelle |
|--------|--------|--------|
| `App/` | @main Entry Point, App-Konfiguration | Neu (aus beiden) |
| `Kernel/` | TheBrain, Guards, Syntax, TaskRepository | Merge aus beiden |
| `EventSourcing/` | Journal, Replayer, RAMState, StateDiff, ValueCoder | iMOPS-Haccp |
| `Persistence/` | SwiftData Models (HACCPRecord, Auftrag, etc.) | Beide → SwiftData |
| `Security/` | AuditTrail, IntegrityVerifier, Auth, Timestamps | iMOPS-Haccp |
| `UI/Views/` | Alle SwiftUI Views | test25B (angepasst) |
| `UI/ViewModels/` | MVVM ViewModels | test25B (angepasst) |
| `ChefIQ/` | AI-Subsystem (OCR, Gemini, Scanner, Knowledge) | test25B |
| `Export/` | HACCPExporter (CSV, JSON, Text) | iMOPS-Haccp |
| `Services/` | Business Logic, Importer, RCAStore | test25B |
| `Resources/` | JSON, CSV, Assets | test25B |

## Persistence-Entscheidung

**SwiftData** wird die einzige Persistence-Schicht.
- iMOPS-Haccp nutzt bereits SwiftData → bleibt
- test25B nutzt CoreData → wird migriert zu SwiftData @Model

## Merge-Reihenfolge

1. Phase 1: Diese Struktur ✓
2. Phase 2: Kernel (TheBrain merge aus beiden + Guards)
3. Phase 3: Event-Sourcing (aus iMOPS-Haccp kopieren)
4. Phase 4: Security (aus iMOPS-Haccp kopieren)
5. Phase 5: UI (aus test25B adaptieren)
6. Phase 6: Guards bauen + Tests schreiben
