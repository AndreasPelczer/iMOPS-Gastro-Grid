# iMOPS Gastro-Grid — Android Migration Plan

## Option A: Native Kotlin + Jetpack Compose

**Entscheidung:** Vollständiger Neubau als native Android-App mit identischer Architektur.

---

## 1. Bestandsaufnahme iOS

| Metrik | Wert |
|---|---|
| Swift-Dateien | 173 |
| Lines of Code (App) | 29.312 |
| SwiftUI Views | 55 Screens |
| Tests | 375 (18 Dateien, 5.867 LOC) |
| Externe Deps | 1 (Google Gemini AI) |
| Architektur | Kernel (TheBrain) + Event-Sourcing + MVVM |
| Min. iOS Version | 17.0+ |

---

## 2. Technologie-Mapping iOS → Android

| iOS | Android | Anmerkung |
|---|---|---|
| **Swift** | **Kotlin** | Syntax-nah, einfachster Sprachwechsel |
| **SwiftUI** | **Jetpack Compose** | Beide deklarativ, ähnliches Paradigma |
| **CoreData / SwiftData** | **Room DB** | SQLite-basiert, Annotations statt @Model |
| **CloudKit** | **Firebase Firestore** oder eigener Server | Kein 1:1-Pendant, muss designed werden |
| **CryptoKit (SHA-256)** | **java.security.MessageDigest** | 1:1 portierbar |
| **DispatchQueue (serial)** | **Kotlin Coroutines + limitedParallelism(1)** | Gleiche Semantik |
| **@Observable** | **StateFlow / MutableStateFlow** | Reactive UI-Binding |
| **@State / @Binding** | **remember { mutableStateOf() }** | Compose State-Management |
| **@Environment** | **CompositionLocal** | Dependency Injection im UI-Tree |
| **NavigationStack** | **Jetpack Navigation Compose** | Ähnlich, aber eigene API |
| **AVFoundation (Camera)** | **CameraX** | Modernste Android Camera API |
| **Vision (OCR)** | **ML Kit Text Recognition** | Google-native, sogar einfacher |
| **Google Generative AI** | **Google Generative AI (Android)** | Gleiche SDK, nativ für Android |
| **XCTest** | **JUnit 5 + Kotest** | Standard Android Testing |
| **UIDevice.identifierForVendor** | **Firebase Installation ID** | Geräte-Identifikation |

---

## 3. Architektur-Blueprint Android

```
┌──────────────────────────────────────────┐
│  Jetpack Compose UI (55 Screens)         │
│  - Material 3 Design System              │
│  - Navigation Compose (Tabs + Drawer)    │
│  - CameraX Integration                   │
└──────────┬───────────────────────────────┘
           │ StateFlow<T>
           ↓
┌──────────────────────────────────────────┐
│  ViewModels (Hilt-injected)              │
│  - EventListViewModel                    │
│  - DispatcherViewModel                   │
│  - SettingsViewModel                     │
└──────────┬───────────────────────────────┘
           │
           ↓
┌──────────────────────────────────────────┐
│  TheBrain (Kernel)                       │
│  - ConcurrentHashMap + Mutex             │
│  - set() / get() / kill() / killTree()   │
│  - MUMPS-style ^NAMESPACE.ID.FIELD       │
│  - Meier-Score via StateFlow             │
└──────────┬───────────────────────────────┘
           │ suspend fun
           ↓
┌──────────────────────────────────────────┐
│  Event-Sourcing Layer                    │
│  - Journal (Room DB, append-only)        │
│  - Replayer (deterministisches Rebuild)  │
│  - ValueCoder (S:/I:/D:/B:/T: Prefixes)  │
└──────────┬───────────────────────────────┘
           │
           ↓
┌──────────────────────────────────────────┐
│  Persistence & Security                  │
│  - Room DB (iMOPSEvent, AuditLogEntry)   │
│  - AuditTrail (SHA-256 Hash-Chain)       │
│  - BackupManager (JSON + Checksum)       │
└──────────┬───────────────────────────────┘
           │
           ↓
┌──────────────────────────────────────────┐
│  Sync Engine                             │
│  - Firebase Firestore / Realtime DB      │
│  - ConflictResolver (LWW + HACCP FWW)    │
│  - Offline-First mit lokalem Journal     │
└──────────────────────────────────────────┘
```

---

## 4. Phasen-Plan

### Phase 1: Fundament (Wochen 1–3)

**Ziel:** Kernel + Persistence stehen, App bootet und kann Daten speichern.

| Task | Swift-Quelle | Kotlin-Ziel | Aufwand |
|---|---|---|---|
| Projekt-Setup (Gradle, Hilt, Room, Navigation) | — | build.gradle.kts | 2 Tage |
| TheBrain.kt portieren | TheBrain.swift (700 LOC) | Kernel/TheBrain.kt | 3 Tage |
| ValueCoder.kt | ValueCoder.swift | EventSourcing/ValueCoder.kt | 0.5 Tage |
| iMOPSEvent Room Entity | iMOPSEvent.swift | Room @Entity | 0.5 Tage |
| Journal.kt (append + fetch) | Journal.swift | EventSourcing/Journal.kt | 2 Tage |
| Replayer.kt | Replayer.swift | EventSourcing/Replayer.kt | 1 Tag |
| AuditTrail.kt (SHA-256 Chain) | AuditTrail.swift | Security/AuditTrail.kt | 2 Tage |
| AuditLogEntry + SyncMetadata Entities | SwiftData Models | Room @Entity | 1 Tag |
| KernelValidator.kt | KernelValidator.swift | Kernel/KernelValidator.kt | 1 Tag |
| BootLoader + Schema Migration | SchemaMigrator.swift | Room Migrations | 1 Tag |
| **Unit Tests Phase 1** | TheBrainTests + JournalTests + ReplayerTests | JUnit 5 | 2 Tage |

**Gesamt Phase 1: ~15 Arbeitstage**

---

### Phase 2: HACCP Core (Wochen 4–5)

**Ziel:** Temperatur, Reinigung, PRP-Stores funktionieren. HACCP-Compliance steht.

| Task | Swift-Quelle | Aufwand |
|---|---|---|
| TemperatureStore.kt | TemperatureStore.swift | 1.5 Tage |
| CleaningStore.kt (4-Augen-Prinzip) | CleaningStore.swift | 1.5 Tage |
| HACCPValidator.kt (CCP-01, CCP-02) | HACCPValidator.swift | 1 Tag |
| PRP Stores (Allergen, Pest, Supplier, etc.) | 10 PRP Stores | 3 Tage |
| HACCPRecord + SOPDocument Entities | SwiftData Models | 1 Tag |
| Export: CSV + JSON | HACCPExporter.swift | 1 Tag |
| Export: PDF (iText oder Android PDF API) | HACCPPDFExporter.swift | 2 Tage |
| **Unit Tests Phase 2** | PRPStoreTests + ValidatorTests | 1.5 Tage |

**Gesamt Phase 2: ~12 Arbeitstage**

---

### Phase 3: Dispatcher & Rollen-System (Wochen 6–7)

**Ziel:** Login, Rollen (Crew/Dispatcher/Director), Task-Verwaltung.

| Task | Swift-Quelle | Aufwand |
|---|---|---|
| KernelDispatcherService.kt | KernelDispatcherService.swift (9 KB) | 2 Tage |
| KernelStatusManager.kt | KernelStatusManager.swift | 1.5 Tage |
| KernelEmployee / KernelEvent / KernelAuftrag | Kernel Entities | 2 Tage |
| Einsatz + Arbeitsschritt + Zuordnung | KernelEntities.swift | 1.5 Tage |
| Meier-Score Integration (Fieberkurve) | TheBrain.refreshMeierScore() | 1 Tag |
| AppSession (Rollen-Management) | AppSession.swift | 1 Tag |
| PIN-Auth (SHA-256 Hash) | LoginView logic | 0.5 Tage |
| **Unit Tests Phase 3** | DispatcherTests + StatusTests | 1.5 Tage |

**Gesamt Phase 3: ~11 Arbeitstage**

---

### Phase 4: UI — Compose Screens (Wochen 8–12)

**Ziel:** Alle 55 Screens in Jetpack Compose. Größter Block.

#### 4a: Navigation & Shell (3 Tage)
- RootTabView → BottomNavigation + NavigationHost
- Sidebar (Tablet) → NavigationRail oder ModalDrawer
- Login Screen (Compose)

#### 4b: Kern-Screens (8 Tage)
| Screen | iOS LOC | Compose-Aufwand |
|---|---|---|
| EventListView | 300 | 1 Tag |
| EventDetailView | 1.053 | 2–3 Tage |
| DispatcherDashboardView | 652 | 1.5 Tage |
| CrewPlanningView | 525 | 1.5 Tage |
| MitarbeiterAufgabenView | 370 | 1 Tag |

#### 4c: HACCP & Compliance Screens (5 Tage)
| Screen | iOS LOC | Compose-Aufwand |
|---|---|---|
| HygieneCockpitView | 408 | 1 Tag |
| CleaningDashboardView | ~400 | 1 Tag |
| AuditPlanView + AuditDetailView | 391+ | 1.5 Tage |
| TemperatureViews | ~300 | 1 Tag |
| AuditLogView + AuditHubView | ~300 | 0.5 Tage |

#### 4d: Wissen & AI Screens (3 Tage)
- ProductKnowledgeDetailView (450 LOC)
- LexikonListView + LexikonDetailView
- AllergenMatrixView
- AIDetailView

#### 4e: RCA, Food Safety, Supplier (3 Tage)
- RCAHubView (500 LOC) + RCADetailView
- RecallSimulationView
- FoodDefenceCheckView + FoodFraudListView
- PestControlMapView
- SupplierListView + SupplierDetailView

#### 4f: Settings, Export, Admin (2 Tage)
- SettingsView (814 LOC) → Preferences + Backup UI
- ExportView
- SystemDiagnosticView
- KPIDashboardView

#### 4g: Onboarding & Hilfe (3 Tage)
- BetriebSetupView (5-Step Wizard)
- GuidedTourOverlay
- HelpPanelView
- NotfallplanView + NotfallModusView
- FirstRunOverlay

#### 4h: Spezial-Komponenten (2 Tage)
- QuickActionFAB (Animation)
- CalendarStripView (Horizontal Scroll)
- PapierFallbackGenerator (Druck-Layouts)

**Gesamt Phase 4: ~29 Arbeitstage**

---

### Phase 5: Sync-Layer (Wochen 13–14)

**Ziel:** Multi-Device Sync ohne CloudKit.

| Task | Aufwand |
|---|---|
| Firebase Firestore Setup + Schema Design | 1 Tag |
| SyncEngine.kt (Push: Journal → Firestore) | 2 Tage |
| SyncEngine.kt (Pull: Firestore → lokales Journal) | 2 Tage |
| ConflictResolver.kt (LWW + HACCP FWW) | 1 Tag |
| NetworkMonitor.kt (ConnectivityManager) | 0.5 Tage |
| SyncMetadata Tracking (Change Tokens) | 1 Tag |
| Offline-Queue + Retry-Logik | 1 Tag |
| **Integration Tests** | 2 Tage |

**Gesamt Phase 5: ~10 Arbeitstage**

> **Alternative:** Wenn iOS + Android den gleichen Sync nutzen sollen,
> Firebase Firestore als gemeinsames Backend aufbauen und iOS von
> CloudKit auf Firestore migrieren. Aufwand +3 Tage iOS-Seite.

---

### Phase 6: ChefIQ — AI + Kamera + OCR (Wochen 15–16)

**Ziel:** AI-Features identisch verfügbar.

| Task | Aufwand |
|---|---|
| Google Generative AI SDK (Android) Setup | 0.5 Tage |
| GeminiClinicalService.kt | 1 Tag |
| CameraX Integration (ScannerView) | 2 Tage |
| ML Kit Text Recognition (OCR) | 1 Tag |
| Photo Picker Integration | 0.5 Tage |
| ScannerViewModel.kt | 1 Tag |
| ChefIQ UI Screens (10 Compose Screens) | 2 Tage |
| **Tests** | 1 Tag |

**Gesamt Phase 6: ~9 Arbeitstage**

---

### Phase 7: Backup, Polish & Release (Wochen 17–18)

| Task | Aufwand |
|---|---|
| BackupManager.kt (JSON Export/Import + SHA-256) | 1.5 Tage |
| IntegrityVerifier.kt | 1 Tag |
| SystemDiagnostic.kt (Boot-Check) | 1 Tag |
| Retention Policies (Journal 90d, Audit 365d) | 0.5 Tage |
| Paper Fallback Generator (PDF Druckformulare) | 1.5 Tage |
| Material 3 Theme + Color System | 1 Tag |
| Dark Mode Support | 0.5 Tage |
| Tablet Layout Optimierung | 1 Tag |
| Performance Profiling (Baseline Profiles) | 1 Tag |
| **End-to-End Tests** | 2 Tage |
| Google Play Store Setup + Listing | 1 Tag |

**Gesamt Phase 7: ~12 Arbeitstage**

---

## 5. Gesamtübersicht

| Phase | Inhalt | Arbeitstage |
|---|---|---|
| **1** | Fundament (Kernel, Journal, Audit) | 15 |
| **2** | HACCP Core (Temperatur, Reinigung, PRP) | 12 |
| **3** | Dispatcher & Rollen | 11 |
| **4** | UI (55 Compose Screens) | 29 |
| **5** | Sync-Layer (Firebase) | 10 |
| **6** | ChefIQ (AI, Camera, OCR) | 9 |
| **7** | Backup, Polish, Release | 12 |
| | | |
| **TOTAL** | | **98 Arbeitstage** |

### Zeitplan-Szenarien

| Szenario | Dauer | Annahme |
|---|---|---|
| **Du selbst, Vollzeit** | **~4.5 Monate** | Du kennst die Domäne, lernst Kotlin/Compose on-the-fly |
| **Du + 1 Android-Dev** | **~2.5–3 Monate** | Du machst Kernel+Logic, Dev macht UI+Sync |
| **Erfahrener Android-Dev allein** | **~5–6 Monate** | Muss Domäne + Architektur erst verstehen |

---

## 6. Risiken & Gegenmaßnahmen

| Risiko | Impact | Gegenmaßnahme |
|---|---|---|
| CloudKit → Firebase Migration | HOCH | Firestore von Anfang an als gemeinsames Backend designen |
| SwiftUI Animations → Compose | MITTEL | Erst funktional, Animationen als letzten Schritt |
| PDF-Generierung Android | MITTEL | iText-Lizenz prüfen (AGPL) oder Android PDF API nutzen |
| Tablet-Layout Unterschiede | NIEDRIG | Material 3 WindowSizeClass nutzen |
| Camera API Unterschiede | MITTEL | CameraX ist moderner als AVFoundation, aber andere API |
| Play Store Review (HACCP Claims) | NIEDRIG | Keine medizinischen Claims, reine Dokumentation |

---

## 7. Quick-Start: TheBrain in Kotlin (Proof of Concept)

```kotlin
// TheBrain.kt — Kotlin-Port des Kernels (Auszug)

@Singleton
class TheBrain @Inject constructor(
    private val journal: Journal,
    private val auditTrail: AuditTrail
) {
    private val storage = ConcurrentHashMap<String, Any>()
    private val kernelDispatcher = Dispatchers.IO.limitedParallelism(1)

    private val _meierScore = MutableStateFlow(0)
    val meierScore: StateFlow<Int> = _meierScore.asStateFlow()

    suspend fun set(path: String, value: Any, audit: Boolean = true) {
        withContext(kernelDispatcher) {
            storage[path] = value
        }
        if (audit) {
            val encoded = ValueCoder.encode(value)
            journal.append(EventType.SET, path, encoded)
            auditTrail.log(action = "SET", key = path)
        }
        refreshMeierScore()
    }

    suspend fun <T> get(path: String): T? {
        return withContext(kernelDispatcher) {
            @Suppress("UNCHECKED_CAST")
            storage[path] as? T
        }
    }

    suspend fun kill(path: String, audit: Boolean = true) {
        withContext(kernelDispatcher) {
            storage.remove(path)
        }
        if (audit) {
            journal.append(EventType.KILL, path, null)
            auditTrail.log(action = "KILL", key = path)
        }
        refreshMeierScore()
    }

    suspend fun killTree(prefix: String, audit: Boolean = true) {
        withContext(kernelDispatcher) {
            storage.keys.filter { it.startsWith(prefix) }.forEach { storage.remove(it) }
        }
        if (audit) {
            journal.append(EventType.KILLTREE, prefix, null)
        }
    }

    fun keys(prefix: String): List<String> =
        storage.keys.filter { it.startsWith(prefix) }.sorted()

    fun entityIDs(namespace: String): List<String> =
        storage.keys
            .filter { it.startsWith("^$namespace.") }
            .map { it.removePrefix("^$namespace.").substringBefore(".") }
            .distinct()

    private fun refreshMeierScore() {
        // Pelczer-Matrix: Kognitive Last der Küchenbrigade
        val openTasks = keys("^TASK.")
            .filter { it.endsWith(".STATUS") }
            .filter { storage[it] == "OPEN" }

        val totalWeight = openTasks.sumOf { key ->
            val id = key.removePrefix("^TASK.").removeSuffix(".STATUS")
            (storage["^TASK.$id.WEIGHT"] as? Int) ?: 10
        }

        val staffCount = entityIDs("BRIGADE").size.coerceAtLeast(1)
        val capacity = staffCount * 20

        // Fatigue: ältester offener Task
        val oldestHours = openTasks.mapNotNull { key ->
            val id = key.removePrefix("^TASK.").removeSuffix(".STATUS")
            (storage["^TASK.$id.CREATED"] as? Double)?.let {
                (System.currentTimeMillis() / 1000.0 - it) / 3600.0
            }
        }.maxOrNull() ?: 0.0

        val fatigue = 1.0 + (oldestHours / 10.0)
        val raw = (totalWeight.toDouble() / capacity) * fatigue * 100
        val score = raw.toInt().coerceIn(0, 100)

        _meierScore.value = score
    }
}
```

---

## 8. Empfohlene Android-Dependencies

```kotlin
// build.gradle.kts (app)
dependencies {
    // Core
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.lifecycle:lifecycle-runtime-ktx:2.8.4")

    // Compose
    implementation(platform("androidx.compose:compose-bom:2024.09.00"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material3:material3-window-size-class")
    implementation("androidx.navigation:navigation-compose:2.8.0")
    implementation("androidx.activity:activity-compose:1.9.1")

    // Room (Persistence)
    implementation("androidx.room:room-runtime:2.6.1")
    implementation("androidx.room:room-ktx:2.6.1")
    ksp("androidx.room:room-compiler:2.6.1")

    // Hilt (DI)
    implementation("com.google.dagger:hilt-android:2.51.1")
    ksp("com.google.dagger:hilt-compiler:2.51.1")
    implementation("androidx.hilt:hilt-navigation-compose:1.2.0")

    // Firebase (Sync)
    implementation(platform("com.google.firebase:firebase-bom:33.2.0"))
    implementation("com.google.firebase:firebase-firestore-ktx")

    // Google AI (Gemini)
    implementation("com.google.ai.client.generativeai:generativeai:0.9.0")

    // CameraX
    implementation("androidx.camera:camera-camera2:1.3.4")
    implementation("androidx.camera:camera-lifecycle:1.3.4")
    implementation("androidx.camera:camera-view:1.3.4")

    // ML Kit (OCR)
    implementation("com.google.mlkit:text-recognition:16.0.0")

    // PDF Export
    implementation("com.itextpdf:itext7-core:8.0.4")

    // Testing
    testImplementation("junit:junit:5.10.3")
    testImplementation("io.kotest:kotest-runner-junit5:5.9.1")
    testImplementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.8.1")
    androidTestImplementation("androidx.compose.ui:ui-test-junit4")
}
```

---

## 9. Nächste Schritte

1. **Sofort:** Kotlin + Compose Grundlagen auffrischen (wenn nötig)
2. **Woche 1:** Android Studio Projekt aufsetzen, TheBrain.kt als ersten Proof-of-Concept
3. **Woche 2:** Journal + Room DB, erste Tests grün
4. **Woche 3:** AuditTrail + Replayer, Kernel boots
5. **Ab Woche 4:** Feature-by-Feature nach Phasen-Plan

---

---

## 10. Entwickler-Kontext (Andreas Pelczer)

> Diese Infos sind für den Moment gedacht, wenn die Android-Migration
> tatsächlich startet — frühestens in 3 Monaten (ab ca. Mai 2026).

### Hintergrund

- **53 Jahre alt** (Stand Feb. 2026)
- **30 Jahre Gastro-Erfahrung** — das ist die Domain-Expertise hinter iMOPS
- **4 Jahre Coden** insgesamt, davon 1 Jahr Bootcamp (Kotlin + Swift)
- **Bootcamp (ca. 2022):** Noch die "alte" Android-Welt gelernt — XML-Layouts,
  `findViewById`, `RecyclerView.Adapter`, das volle Programm
- Vorher: BASIC-Grundlagen und "Hallo Welt in jeder Sprache"
- **iMOPS-Kernel in 3 Monaten gebaut** (iOS/SwiftUI) — kennt die Architektur in- und auswendig

### Relevanz für die Migration

- **Kotlin ist bekannt** aus dem Bootcamp — Syntax muss nur aufgefrischt werden
- **RecyclerView-Erfahrung ist irrelevant** — Jetpack Compose ersetzt das komplett
- **SwiftUI → Compose Übergang** wird smooth, weil beide deklarativ und konzeptionell fast identisch:

  | SwiftUI (bekannt) | Compose (neu) |
  |---|---|
  | `@State var` | `mutableStateOf()` |
  | `@Binding` | Parameter + Callback `(value, onValueChange)` |
  | `@Observable` | `StateFlow` / `MutableStateFlow` |
  | `@Environment` | `CompositionLocal` |
  | `List { ForEach }` | `LazyColumn { items() }` |
  | `NavigationStack` | `NavHost + composable()` |
  | `.sheet()` / `.fullScreenCover()` | `ModalBottomSheet` / `Dialog` |
  | `.onAppear` | `LaunchedEffect(Unit)` |
  | `.task { }` | `LaunchedEffect(key) { }` |
  | `@ViewBuilder` | `@Composable` |

- **Größter Vorteil:** 30 Jahre Küchen-Domain-Wissen. Kein externer Entwickler
  hat dieses Verständnis dafür, was ein Sous-Chef um 6 Uhr morgens auf dem
  Handy braucht und warum 3 Klicks zu viel die App unbenutzbar machen.

### Historischer Kontext (Feb. 2026)

- Jetpack Compose ist seit Juli 2021 stable (1.0), Anfang 2026 bei ~1.7+
- Google und Apple haben beide von React gelernt (deklarativ, State-driven UI)
- Flutter war intern bei Google der Katalysator für Compose
- Die Konvergenz SwiftUI ↔ Compose macht die Migration deutlich einfacher
  als es noch 2020 gewesen wäre
- Compose hat die RecyclerView-Adapter-Hölle komplett abgelöst:
  **3 Zeilen `LazyColumn` statt 50+ Zeilen Adapter-Boilerplate**

---

*Erstellt: 2026-02-11*
*Entwickler-Kontext ergänzt: 2026-02-11*
*Basis: iMOPS Gastro-Grid iOS (173 Swift-Dateien, 29.312 LOC)*
*Ziel: Native Android App mit identischer Architektur und Feature-Parität*
