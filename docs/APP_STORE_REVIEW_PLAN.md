# Apple App Store Review — Fix Plan

**Erstellt:** 2026-02-14
**Branch:** `claude/fix-app-store-review-fZPby`
**Status:** Plan — Awaiting Implementation

---

## Zusammenfassung

Apple-Review-Audit hat 9 Problembereiche identifiziert. Nach Codebase-Analyse:
- **1 Task bereits erledigt** (API Key)
- **1 Task teilweise erledigt** (Info.plist Camera)
- **6 Tasks offen** (in diesem PR)
- **1 Task separater PR** (AIProvider Protocol)

---

## Entscheidungsprotokoll

| Entscheidung | Gewählt | Begründung |
|---|---|---|
| print() Strategie | `os.Logger` | Apple Best Practice. Strukturiertes Logging mit Levels (debug/info/error), filterfähig in Console.app, kein Performance-Impact in Release. Wartungsfreundlicher als hunderte `#if DEBUG` Blöcke. |
| AIProvider Protocol | Separater PR | Diesen PR schlank halten — nur Apple-Review-Fixes. Architektur-Umbau separat. |
| ClinicalAnalysis Rename | Ja → `NutritionAnalysis` | Apple scannt Binary-Symbole, nicht nur UI-Strings. "Clinical" ist semantisch falsch (Nährwertdaten ≠ klinische Daten). JSON-Response nutzt Property-Namen, nicht Struct-Namen → kein Breaking Change. Jetzt umbenennen ist günstiger als später. |
| Plan dokumentieren | Ja, in docs/ | Nachvollziehbarkeit und Wissenstransfer. |

---

## Ist-Zustand nach Analyse

### Task 1 — API Key: BEREITS ERLEDIGT ✅

- `Constants.swift` lädt Key aus `Secrets.plist` (Commit `c2765b6`)
- `.gitignore` schließt `Secrets.plist` aus
- `Secrets.plist.template` existiert als Referenz

**ACHTUNG — Manuelle Aktion erforderlich:**
Der alte Key `AIzaSyBt7coSQVygAzSEQOP3YipVqES_pnrBtGo` ist noch in der Git-History (Commit `e3f5620`).
→ **Andreas muss den Key in der Google Cloud Console sofort rotieren/invalidieren.**
→ Optional: Git-History mit BFG Repo-Cleaner bereinigen (nur nötig wenn Repo public wird).

### Task 2 — Info.plist: TEILWEISE ERLEDIGT

- `NSCameraUsageDescription` existiert in `project.pbxproj` (Debug + Release), aber mit generischem Text
- `NSFaceIDUsageDescription` fehlt komplett

### "Diagnose" Vorkommen: KEIN HANDLUNGSBEDARF

Die "Diagnose"-Stellen beziehen sich auf System-Diagnostik (App-Health, Feedback-Export), nicht medizinisch:
- `SystemDiagnostic.swift` — App-Integritätscheck
- `SystemDiagnosticView.swift` — "Diagnose starten" Button
- `FeedbackView.swift` — "Diagnose-Log exportieren"
- `SettingsView.swift` — "Feedback & Diagnose" Section
- `SyncEngine.swift` — "Letzter Sync-Report (für Diagnose)"

Apple wird diese nicht als "Medical Device" flaggen.

---

## Implementierungsplan

### Phase 1 — KRITISCH (Apple Reject Prevention)

#### 1.1 Info.plist: FaceID + Camera-Text Update

**Datei:** `iMOPS-Gastro-Grid.xcodeproj/project.pbxproj`

**Änderungen:**
- Camera-Text aktualisieren (2 Stellen: Debug + Release Build Config):
  - Alt: `"Die App benötigt Zugriff auf die Kamera für den Scanner."`
  - Neu: `"iMOPS benötigt Kamerazugriff für die Produkterkennung und Qualitätskontrolle mit ChefIQ Vision."`
- FaceID-Key hinzufügen (in beiden Build Configs):
  - `INFOPLIST_KEY_NSFaceIDUsageDescription = "iMOPS verwendet Face ID zur sicheren Mitarbeiter-Authentifizierung und HACCP-konformen Zugangskontrolle.";`

#### 1.2 fatalError() → Error Handling

**Datei:** `iMOPS-Gastro-Grid/Services/Persistence.swift`

**Änderungen:**
- Zeile 28 (Preview-Kontext): `fatalError()` → Logger.error + leeres Result (Preview-Context ist non-critical)
- Zeile 41: Force Unwrap `container.persistentStoreDescriptions.first!` → `guard let` mit In-Memory-Fallback
- Zeile 63 (Store Loading): `fatalError()` → Logger.error + In-Memory-Store als Fallback (User kann weiterarbeiten, Daten werden beim nächsten Start erneut geladen)
- `import os` hinzufügen für Logger

### Phase 2 — HOCH (Risk Reduction)

#### 2.1 "klinisch" → "ernährungsfachlich" ersetzen

7 Stellen in 5 Dateien:

| Datei | Zeile | Alt | Neu |
|---|---|---|---|
| `ChefIQ/Core/Constants.swift` | 20 | `klinische ChefIQ-Engine` | `ChefIQ Fachanalyse-Engine` |
| `ChefIQ/Views/ResultDetailView.swift` | 73 | `Vollständige klinische Analyse` | `Vollständige Fachanalyse` |
| `ChefIQ/Services/GeminiClinicalService.swift` | 6 | `medizinisch-klinische Nachrichtendienst` | `ernährungsfachlicher Analysedienst` |
| `ChefIQ/Services/GeminiClinicalService.swift` | 21 | `detaillierte klinische Analyse` | `detaillierte ernährungsfachliche Analyse` |
| `ChefIQ/Views/Components/KnowledgeHubView.swift` | 19 | `klinischem Flair` | `fachlichem Flair` |
| `ChefIQ/Models/ClinicalAnalysis.swift` | 5 | `klinische Auswertung` | `ernährungsfachliche Auswertung` |
| `ChefIQ/Models/ClinicalAnalysis.swift` | 16 | `klinische Verzehrempfehlung` | `ernährungsfachliche Verzehrempfehlung` |

#### 2.2 ClinicalAnalysis → NutritionAnalysis Rename

**Betroffene Dateien (Struct-Name + Typ-Referenzen):**
- `ChefIQ/Models/ClinicalAnalysis.swift` — Struct-Definition
- `ChefIQ/Models/Product.swift` — Property `clinicalAnalysis: ClinicalAnalysis?`
- `ChefIQ/Models/LexikonEintrag.swift` — Property `analysis: ClinicalAnalysis?`
- `ChefIQ/Services/GeminiClinicalService.swift` — Return-Typ
- `ChefIQ/Views/Components/AIDetailView.swift` — Parameter-Typ
- Alle Stellen die `ClinicalAnalysis` referenzieren

**Hinweis:** JSON-Keys (beValue, calories, etc.) bleiben unverändert — Gemini-API-Kompatibilität bleibt bestehen.

#### 2.3 Disclaimer in ChefIQ Views

**Text:** `"Fachliche Richtwerte für Küchenprofis. Kein Ersatz für medizinische oder diätologische Beratung."`

**Platzierung:**
- `ResultDetailView.swift` — unter dem Analyse-Ergebnis
- `AIDetailView.swift` — am Ende der Detail-Ansicht

Font: `.caption2`, Farbe: `.secondary`

#### 2.4 DemoSeeder + DebugSeeder hinter #if DEBUG

**Dateien:**
- `Services/DemoSeeder.swift` — Gesamten Inhalt in `#if DEBUG` wrappen
- `Services/DebugSeeder.swift` — Prüfen ob vollständig gewrappt (teilweise vorhanden)
- `UI/Views/SettingsView.swift` (Z.273-284) — Button + Text für "Demodaten laden" in `#if DEBUG` wrappen

#### 2.5 print() → os.Logger

**Strategie:**
1. Pro Modul einen Logger definieren:
   ```swift
   import os
   private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "ModulName")
   ```
2. Mapping:
   - `print("✅ ...")` → `logger.info("...")`
   - `print("❌ ...")` → `logger.error("...")`
   - `print("⚠️ ...")` → `logger.warning("...")`
   - `print("Debug: ...")` / sonstige → `logger.debug("...")`
3. Emoji-Prefixes entfernen (Logger hat eigene Level-Markierung)

**Betroffene Dateien (138 print-Stellen):**
- `Sync/SyncEngine.swift` — 23 prints
- `Kernel/TheBrain.swift` — 22 prints
- `Kernel/BootLoader.swift` — 11 prints
- `Services/DemoSeeder.swift` — 4 prints (wird #if DEBUG, print bleibt)
- `Services/Persistence.swift` — 1 print
- `EventSourcing/Journal.swift` — 5 prints
- `Security/AuditTrail.swift` — 3 prints
- `App/iMOPSGastroGridApp.swift` — 3 prints
- Plus ~66 prints in weiteren Dateien

**Ausnahme:** In `DemoSeeder.swift` und `DebugSeeder.swift` können prints bleiben, da die gesamte Datei ohnehin `#if DEBUG` wird.

---

## Nicht in diesem PR

### AIProvider Protocol (separater Follow-up PR)

- `AIProvider` Protocol mit `analyze()` und `analyzeImage()`
- `GeminiFlashProvider` (aktueller Code refactored)
- `ClaudeProvider` (für komplexe Analyse)
- `AIRouter` mit Task-basiertem Routing
- Grund für Separation: PR schlank halten, Apple-Review-Fixes nicht mit Architektur-Refactoring mischen

### Force Unwraps (Task 7) — Optional/Later

24 Force Unwraps im Code. Nicht Apple-Review-kritisch, aber jeder ist ein potenzieller Crash.
Kann als separater Cleanup-PR gemacht werden.

### TODO/FIXME Kommentare (Task 8) — Optional/Later

Separat aufräumen.

---

## Reihenfolge der Commits

1. `fix: Add NSFaceIDUsageDescription + update camera privacy string`
2. `fix: Replace fatalError() with graceful error handling in Persistence`
3. `refactor: Rename ClinicalAnalysis → NutritionAnalysis`
4. `fix: Replace "klinisch" terminology with "ernährungsfachlich"`
5. `feat: Add nutritional disclaimer to ChefIQ result views`
6. `fix: Wrap DemoSeeder/DebugSeeder in #if DEBUG`
7. `refactor: Replace print() with os.Logger across all modules`

---

## Nach dem PR

- [ ] **Andreas:** Gemini API Key in Google Cloud Console rotieren
- [ ] **Andreas:** App Store Review Notes in App Store Connect eintragen:
  `"ChefIQ provides nutritional information and allergen data for kitchen professionals. It is not a medical device and does not provide medical advice or diagnosis."`
- [ ] Clean Build auf echtem iPad testen
- [ ] Submit to App Store Review
