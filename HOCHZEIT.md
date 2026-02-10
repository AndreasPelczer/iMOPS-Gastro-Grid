# iMOPS Hochzeitsanalyse

**Kernel (Motor) + Gastro-Grid (Auto)**
Stand: 10. Februar 2026 | Analyse: Claude für Andreas Pelczer

---

## Status-Übersicht

| Paket | Beschreibung | Status |
|-------|-------------|--------|
| **Bugfix** | eventID-Verknüpfung + Rollen-Routing | ✅ ERLEDIGT |
| **Paket 2** | Testabdeckung kritische Pfade | ✅ ERLEDIGT (3 Wellen, 156 Tests) |
| **Paket 3** | SyncEngine Belastungsprobe | ✅ ERLEDIGT (4 Stufen, 22 Tests) |
| **Paket 1** | CoreData eliminieren | 🔄 Phase A+B erledigt, Phase A erweitert (alle Views) |

---

## Erledigte Bugfixes

### Fix 1 — Einsatz-Event-Verknüpfung (PR merged)
- **Problem**: `KernelEinsatzErstellenSheet` hat `eventID` nie an `einsatzErstellen()` übergeben
- **Lösung**: Event-Picker im Sheet + `eventID: selectedEventID` übergeben
- **Dateien**: `DispatcherDashboardView.swift`

### Fix 2 — Rollenbasiertes Routing (PR merged)
- **Problem**: "Zu erledigen"-Tab zeigte immer `ContentView()` — auch für Crew
- **Lösung**: Crew/Schichtleiter → `MitarbeiterAufgabenView`, Dispatcher/Director → `ContentView`
- **Dateien**: `RootTabView.swift` (Sidebar + TabView)

### Fix 3 — Brücke (war bereits implementiert)
- `KernelZuordnung.loadForEmployee(employeeID:)` in `MitarbeiterAufgabenView` funktionierte bereits
- Wurde durch Fix 2 erreichbar gemacht

---

## Architektur-Analyse

### Die Metapher
- **Kernel (TheBrain)** = Motor: MUMPS-Global-inspirierter In-Memory State-Engine
- **Gastro-Grid** = Auto: SwiftUI-App mit ~164 Swift-Dateien, ~24.500 Zeilen

### Drei kritische Probleme

#### 1. Doppel-Persistenz (CoreData + SwiftData)
- 51 Dateien importieren CoreData, 20 Dateien nutzen SwiftData
- Einweg-Sync: CoreData → Kernel (kein Rückweg)
- KernelBridge manuell aufgerufen, kein Auto-Sync

#### 2. Testabdeckung (12%)
- 6 Test-Dateien, 118 Tests für 164 Source-Dateien
- Boot-Pfad (KernelBridge + Journal + Replayer): 0 Tests
- SyncEngine + ConflictResolver: 0 Tests

#### 3. Multi-Device Sync (ungetestet)
- SyncEngine (605 Zeilen), ConflictResolver (146 Zeilen): 0 Tests
- Clock-Skew, Offline-Recovery, Rebuild-Atomarität: ungeklärt

---

## Umsetzungsplan

### Reihenfolge (nicht verhandelbar)
```
Paket 2 (Tests) → Paket 3 (Sync-Härte) → Paket 1 (Migration)
Erst absichern, dann umbauen.
```

### Paket 2: Testabdeckung

#### Welle 1 — Fundament (Boot-Pfad)
| Test-Datei | Tests | Status |
|-----------|-------|--------|
| KernelBridgeTests | 15 | ✅ |
| JournalTests | 15 | ✅ |
| ReplayerTests | 16 | ✅ |

#### Welle 2 — Sync
| Test-Datei | Tests | Status |
|-----------|-------|--------|
| ConflictResolverTests | 22 | ✅ |
| SyncEngineTests | 16 | ✅ |

#### Welle 3 — Dispatcher + PRP
| Test-Datei | Tests | Status |
|-----------|-------|--------|
| KernelDispatcherServiceTests | 20 | ✅ |
| KernelStatusManagerTests | 28 | ✅ |
| PRPStoreExtendedTests (6 Stores) | 24 | ✅ |

### Paket 3: SyncEngine Belastungsprobe (SyncStressTests.swift)

| Stufe | Beschreibung | Tests | Status |
|-------|-------------|-------|--------|
| Stufe 1 | Determinismus-Beweis (50 Events, 5 Geräte, 100 Iterationen) | 3 | ✅ |
| Stufe 2 | Conflict-Resolution unter Last (5+ Geräte, 100 Events, HACCP) | 4 | ✅ |
| Stufe 3 | Offline-Recovery (7 Tage, 200 Events, HACCP-Seal-Schutz) | 4 | ✅ |
| Stufe 4 | Sequenz-Integrität (Duplikate, Lücken, Hash-Chain, 500er Rebuild) | 11 | ✅ |

### Paket 1: CoreData eliminieren

#### Phase A — Kernel-First (Views lesen aus TheBrain statt CoreData) ✅

| Aktion | Dateien | Status |
|--------|---------|--------|
| KernelEmployee erstellt | `Kernel/KernelEmployee.swift` | ✅ |
| KernelEvent erstellt | `Kernel/KernelEvent.swift` | ✅ |
| BootLoader erstellt | `Kernel/BootLoader.swift` | ✅ |
| BootLoader in App-Start | `App/iMOPSGastroGridApp.swift` | ✅ |
| DispatcherDashboardView (CoreData-frei) | `Phase7/DispatcherDashboardView.swift` | ✅ |
| KernelEinsatzErstellenSheet (CoreData-frei) | `Phase7/DispatcherDashboardView.swift` | ✅ |
| VerantwortlicherDashboardView (CoreData-frei) | `Phase7/VerantwortlicherDashboardView.swift` | ✅ |
| KernelSchrittErstellenSheet (CoreData-frei) | `Phase7/VerantwortlicherDashboardView.swift` | ✅ |
| VerantwortungsUebergabeView (CoreData-frei) | `Phase7/VerantwortungsUebergabeView.swift` | ✅ |

**Ergebnis Phase A**: 3 Phase 7 Views + 2 Sheets komplett von CoreData befreit.
`import CoreData` entfernt, `@FetchRequest` → `KernelEmployee.loadActive()` / `KernelEvent.loadAll()`.
LoginView + CrewPlanningView bleiben auf CoreData (PIN-Sicherheit + CRUD).

#### Phase B — CoreData als Archiv (Entflechtung, Daten-Migration) ✅

| Aktion | Dateien | Status |
|--------|---------|--------|
| KernelAuftrag erstellt (Brain-native Job CRUD) | `Kernel/KernelAuftrag.swift` | ✅ |
| KernelEvent erweitert (alle Properties + CRUD) | `Kernel/KernelEvent.swift` | ✅ |
| BootLoader erweitert (Events + Jobs Sync) | `Kernel/BootLoader.swift` | ✅ |
| EventListViewModel (Brain-backed) | `UI/ViewModels/EventListViewModel.swift` | ✅ |
| AddJobViewModel (Brain-backed) | `UI/ViewModels/AddJobViewModel.swift` | ✅ |
| JobViewModel (Brain-backed) | `UI/ViewModels/JobViewModel.swift` | ✅ |
| JobProgressData (Brain-backed) | `UI/ViewModels/JobProgressData.swift` | ✅ |
| ContentView (CoreData-frei) | `UI/Views/ContentView.swift` | ✅ |
| EventListView (CoreData-frei) | `UI/Views/EventListView.swift` | ✅ |
| EventRowView (CoreData-frei) | `UI/Views/EventRowView.swift` | ✅ |
| AddJobView (CoreData-frei) | `UI/Views/AddJobView.swift` | ✅ |
| AddEventView (CoreData-frei) | `UI/Views/AddEventView.swift` | ✅ |
| EditEventView (CoreData-frei) | `UI/Views/EditEventView.swift` | ✅ |
| EditJobView (CoreData-frei) | `UI/Views/EditJobView.swift` | ✅ |
| EventDetailView (Brain-backed, 691→569 Zeilen) | `UI/Views/EventDetailView.swift` | ✅ |
| AuftragDetailView (Brain-backed) | `UI/Views/AuftragDetailView.swift` | ✅ |
| AuftragRowView (CoreData-frei) | `UI/Views/AuftragRowView.swift` | ✅ |

**Ergebnis Phase B**: 17 Dateien umgebaut (1 neu, 16 modifiziert).
- Alle Views/ViewModels lesen/schreiben via TheBrain statt CoreData
- BootLoader synct CoreData-Daten (Employees + Events + Jobs) beim App-Start in Brain
- Neue Daten werden nur in Brain geschrieben (Journal-Persistenz)
- `import CoreData` bleibt nur in EventDetailView + AuftragDetailView (Knowledge-Subviews: CDProduct, CDLexikonEntry)
- Dual-Status: `^TASK.{id}.STATUS` (Meier-Score) + `^TASK.{id}.JOB_STATUS` (UI)

#### Phase C — CoreData entfernen (0 Imports)
- Persistence/ Verzeichnis entfernen
- KernelBridge eliminieren
- Alle `import CoreData` entfernen

---

## Technische Referenzen

### Schlüsseldateien
| Datei | Rolle |
|-------|-------|
| `Kernel/TheBrain.swift` | Single Source of Truth, In-Memory State |
| `Kernel/KernelBridge.swift` | CoreData → Kernel Brücke (TODO: eliminieren) |
| `Kernel/KernelEmployee.swift` | Kernel-native Employee (Paket 1) |
| `Kernel/KernelEvent.swift` | Kernel-native Event/Auftrag (Paket 1) |
| `Kernel/KernelAuftrag.swift` | Kernel-native Job/Auftrag (Paket 1 Phase B) |
| `Kernel/BootLoader.swift` | Boot-Zeit CoreData→Brain Sync (Paket 1) |
| `EventSourcing/Journal.swift` | Event-Persistenz (SwiftData) |
| `EventSourcing/Replayer.swift` | Crash-Recovery via Event-Replay |
| `Sync/SyncEngine.swift` | Multi-Device CloudKit Sync |
| `Sync/ConflictResolver.swift` | LWW + Protected Paths |
| `Security/AuditTrail.swift` | Blockchain-artige Hash-Chain |
| `Phase7/KernelDispatcherService.swift` | Einsatz/Schritt/Zuordnung CRUD |
| `Phase7/DispatcherDashboardView.swift` | Dispatcher-UI |
| `Phase7/MitarbeiterAufgabenView.swift` | Crew-Aufgaben-UI |
| `UI/Views/RootTabView.swift` | Rollen-Routing |

### Kernel-Namespaces
```
^TASK.{id}.*        — Produktionsaufträge
^ARCHIVE.{id}.*     — Abgeschlossene/archivierte Tasks
^EINSATZ.{id}.*     — Einsätze (mit .auftrag = eventID)
^SCHRITT.{id}.*     — Arbeitsschritte
^ZUORDNUNG.{s}.{e}.*— Mitarbeiter-Zuweisungen
^USER.{id}.*        — Benutzer/Session
^TEMPERATUR.*       — CCP-Monitoring
^AUFTRAG.{id}.*     — Events/Aufträge (Büro-Daten)
^NAV.*              — Navigation/aktiver User
```

### Datenmodell-Kette
```
Event → Einsatz → Arbeitsschritt → Zuordnung → Employee
  │        │           │               │
  │   ^EINSATZ.auftrag │        ^ZUORDNUNG.{s}.{e}
  │                ^SCHRITT.einsatz
  └── CoreData (objectID.lastPathComponent)
```
