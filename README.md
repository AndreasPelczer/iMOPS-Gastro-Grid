# iMOPS Gastro Grid

**Deterministische Produktions- und HACCP-Software für Menschen unter Druck.**

iMOPS Gastro Grid ist eine native iOS- und macOS-App für professionelle Küchen,
Betriebe mit hoher Taktung und Teams, die unter realen Bedingungen arbeiten.

Dieses Projekt basiert auf einem **kernel-zentrierten Zustandsmodell**:
Die Benutzeroberfläche zeigt keinen Zustand an –  
sie **fragt ihn ab**.

---

## Was iMOPS ist – und was nicht

iMOPS ist **kein klassisches Task- oder Projektmanagement-Tool**.

- ❌ keine To-Do-Listen
- ❌ kein Gamification-System
- ❌ kein Workflow-Malbuch

iMOPS ist ein **deterministisches Arbeitssystem**, das Verantwortung,
Abhängigkeiten und Zustände erzwingt – ähnlich industrieller Steuerungssoftware.

> *Correct behavior made easy – incorrect behavior hard.*

---

## Kernidee

Der gesamte Anwendungszustand liegt in einem **zentralen In-Memory-Kernel**
(„TheBrain“), inspiriert von MUMPS/Globals:

- Single Source of Truth
- deterministisch
- offline-first
- crash-resistent
- auditfähig

Die UI ist **nur ein Terminal**.

---

## Rechtliche Dokumente

Alle rechtlichen und Compliance-Dokumente befinden sich im Ordner [`docs/`](docs/):

| Dokument | Beschreibung |
|----------|-------------|
| [Datenschutzerklärung](docs/DATENSCHUTZERKLAERUNG.md) | DSGVO-konforme Datenschutzerklärung |
| [EULA](docs/EULA.md) | Endbenutzer-Lizenzvereinbarung |
| [Haftungsausschluss](docs/HAFTUNGSAUSSCHLUSS.md) | Haftungsausschluss (EU-VO 852/2004) |
| [Impressum](docs/IMPRESSUM.md) | Impressum gemäß § 5 TMG |
| [Nutzungsbedingungen](docs/NUTZUNGSBEDINGUNGEN.md) | Allgemeine Nutzungsbedingungen (AGB) |

---

```markdown
## Architekturüberblick

```
App Start
  → BootLoader
    → Journal Replay (Event Sourcing)
    → TheBrain (In-Memory Kernel)
    → SchemaMigrator (Schema-Versionierung)
    → validateBootState()
  → UI (SwiftUI) ← fragt Kernel ab
```

| Schicht | Beschreibung |
|---------|-------------|
| **Kernel** | TheBrain (MUMPS-inspirierter In-Memory Key-Value Store), Guards, Syntax, TaskRepository |
| **EventSourcing** | Append-only Journal, Replayer, RAMState, StateDiff, ValueCoder |
| **Security** | AuditTrail (Hash-Chain), IntegrityVerifier, Authentifizierung, Timestamps |
| **Persistence** | SwiftData / CoreData Models (HACCPRecord, Auftrag, Employee, etc.) |
| **Sync** | CloudKit-basierte Multi-Device-Synchronisation mit ConflictResolver |
| **PRP** | Präventivprogramme: Allergen, Reinigung, Schädling, Temperatur, Supplier, KPI, Recall, FoodDefence, FoodFraud, Audit |
| **ChefIQ** | AI-Subsystem: OCR-Scanner, Gemini-Anbindung, Produkterkennung, Wissensdatenbank |
| **Export** | HACCP-Export (CSV, JSON, Text, PDF), Papierfallback-Generator |
| **Phase7** | Dispatcher-System: Rollenbasierte Dashboards, Eskalation, Verantwortungsübergabe |
| **Services** | Business Logic, Importer, Branchenkatalog, Backup, Seeder |
| **UI** | SwiftUI Views + MVVM ViewModels |

---

## Tech Stack

- **Sprache:** Swift
- **UI:** SwiftUI (native iOS + macOS)
- **Persistence:** SwiftData / CoreData
- **Cloud:** CloudKit (Multi-Device Sync)
- **AI:** Google Gemini API (ChefIQ)
- **Architektur:** Kernel-zentriert, Event Sourcing, MVVM (UI-Schicht)

---

## Plattformen

- iOS
- macOS

---

## Projektstruktur

```
iMOPS-Gastro-Grid/
├── App/                  # Entry Point, App-Konfiguration
├── Kernel/               # TheBrain, Guards, Syntax, SchemaMigrator
├── EventSourcing/        # Journal, Replayer, RAMState
├── Security/             # AuditTrail, IntegrityVerifier, Auth
├── Persistence/          # SwiftData/CoreData Models
├── Sync/                 # CloudKit Bridge, ConflictResolver
├── PRP/                  # Präventivprogramme (10 Stores)
├── ChefIQ/               # AI: OCR, Gemini, Scanner, Wissensdatenbank
├── Export/               # HACCP-Export (CSV, JSON, Text, PDF)
├── Phase7/               # Dispatcher, Eskalation, Rollen
├── Services/             # Business Logic, Backup, Seeder
├── UI/
│   ├── Views/            # SwiftUI Views
│   └── ViewModels/       # MVVM ViewModels
└── Resources/            # JSON, CSV Assets
```

---

## Setup

1. Repository klonen
2. `Secrets.plist.template` → `Secrets.plist` kopieren und API-Keys eintragen
3. In Xcode öffnen (`iMOPS-Gastro-Grid.xcodeproj`)
4. Build & Run (iOS Simulator oder macOS)

---

## Lizenz

Siehe [EULA](docs/EULA.md) und [Nutzungsbedingungen](docs/NUTZUNGSBEDINGUNGEN.md).
```

