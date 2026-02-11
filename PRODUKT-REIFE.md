# iMOPS Gastro-Grid — Produktreife-Status

> Letzte Aktualisierung: 2026-02-11 — Phase C (Datenmigration) abgeschlossen
> Zweck: Ehrliche Übersicht was fertig ist, was fehlt, und in welcher Reihenfolge es angegangen wird.

---

## Legende

| Symbol | Bedeutung |
|--------|-----------|
| ✅ | Fertig und funktionsfähig |
| 🔧 | In Arbeit |
| ❌ | Fehlt komplett |
| ⚠️ | Teilweise vorhanden, Lücken |

---

## 1. Kernfunktionen

| Bereich | Status | Details |
|---------|--------|---------|
| Event-Sourcing + Journal | ✅ | Append-only, Sequence-Counter, Crash-Recovery via Replay |
| Audit-Trail (Blockchain-Hash) | ✅ | SHA256-Chain, verifyIntegrity(), HACCP-konform |
| TheBrain (RAM-Kernel) | ✅ | Thread-safe, serial Queue, get/set/kill/killTree |
| HACCP Temperatur-Erfassung | ✅ | CCP-01 Kern, CCP-02 Kühlung, KernelValidator |
| HACCP Reinigung & Desinfektion | ✅ | 4-Augen-Prinzip, SOP-Referenzen |
| Auftrags-/Einsatzverwaltung | ✅ | KernelAuftrag, KernelEinsatz, Statusmaschine |
| Rollen- und PIN-System | ✅ | Crew/Dispatcher/Director, SHA256-PIN-Hash |
| Multi-Device Sync | ✅ | SyncEngine, ConflictResolver (Last-Write-Wins) |
| Offline-first Architektur | ✅ | Komplett ohne Internet funktionsfähig |
| HACCP-Export | ⚠️ | Text/CSV/JSON vorhanden, **PDF fehlt** |

---

## 2. Onboarding & UX

| Bereich | Status | Details |
|---------|--------|---------|
| BetriebSetupView (5-Schritte-Wizard) | ✅ | Betriebsname, Branche, Produktgruppen, Bereiche, Startmodus |
| FirstRunOverlay | ✅ | Willkommen-Screen mit erster Aktion |
| SichtbarkeitManager | ✅ | Progressive Feature-Freischaltung |
| LoginView + Mitarbeiter-Erstellung | ✅ | PIN-Setup, Rollen-Auswahl |
| Guided Tour durch HACCP-Funktionen | ❌ | Koch muss selbst herausfinden wo was ist |
| In-App Hilfe / Tooltips | ❌ | |

---

## 3. Datenintegrität & Retention

| Bereich | Status | Details |
|---------|--------|---------|
| Journal Retention/Purge | ✅ | purgeEventsOlderThan(days: 90) — Auto-Purge beim Boot |
| AuditTrail Retention/Purge | ✅ | archiveAndPurge(olderThanDays: 365) + RETENTION_PURGE Audit-Eintrag |
| PRP-Daten Cleanup (Temperatur/Reinigung) | ✅ | purgeOldRecords(olderThanDays: 180) in beiden Stores |
| Employee-Löschung Kaskade | ✅ | delete() räumt ^ZUORDNUNG.*.{employeeID}.* mit auf |
| killTree Präzision | ✅ | Exakter Match: key == prefix ODER key.hasPrefix(prefix + ".") |
| Auto-Purge beim App-Start | ✅ | DispatchQueue.global(.utility) nach validateBootState() |
| Settings-UI Datenpflege | ✅ | Sektion mit Zählern + manueller Bereinigung |
| Schema-Versionierung | ✅ | SchemaMigrator mit Registry (Version N→N+1), Boot-Check, Audit-Logging |
| Backup/Restore (Export/Import) | ✅ | BackupManager: JSON-Vollbackup mit Checksum, Validierung, Restore in Settings |

---

## 4. Rechtliches & Compliance

| Bereich | Status | Priorität |
|---------|--------|-----------|
| Datenschutzerklärung | ❌ | **BLOCKER (App Store)** |
| AGB / Nutzungsbedingungen | ❌ | **BLOCKER (App Store)** |
| EULA | ❌ | **BLOCKER (App Store)** |
| Haftungsausschluss (EU-VO 852/2004) | ❌ | **BLOCKER (Kunden)** |
| Impressum | ❌ | HOCH |
| DSGVO-Konformität (Löschrecht etc.) | ❌ | HOCH |

---

## 5. Betriebskonzept

| Bereich | Status | Details |
|---------|--------|---------|
| Notfallplan bei IT-Ausfall | ❌ | Dokument "Was tun wenn iPad kaputt" |
| Papier-Fallback Formulare | ❌ | Leere HACCP-Formulare als PDF |
| Notfall-Modus UI | ❌ | In-App Hinweis + Papier-Export |
| Datenmigration bei Updates | ✅ | SchemaMigrator migriert automatisch beim Boot |
| PDF-Export für Behörden | ❌ | Prüfer wollen PDF, nicht CSV |

---

## 6. Reihenfolge der Umsetzung

### Phase A: Datenintegrität — ERLEDIGT (2026-02-11)
1. ~~Journal Retention~~ — Journal.purgeEventsOlderThan(days: 90)
2. ~~AuditTrail Retention~~ — AuditTrail.archiveAndPurge(olderThanDays: 365)
3. ~~PRP-Daten Cleanup~~ — TemperatureStore/CleaningStore.purgeOldRecords(olderThanDays: 180)
4. ~~Employee-Löschung Kaskade~~ — Zuordnungen werden kaskadiert gelöscht
5. ~~killTree Präzision~~ — Konsistent mit RAMState
6. ~~Auto-Purge beim Boot~~ — Hintergrund-Queue nach validateBootState()
7. ~~Settings-UI Datenpflege~~ — Zähler + manueller Trigger

### Phase B: Rechtliches (VOR APP STORE)
- Anwalt: AGB, Datenschutz, Haftungsausschluss, EULA
- Impressum in der App
- DSGVO: Recht auf Löschung implementieren

### Phase C: Datenmigration — ERLEDIGT (2026-02-11)
1. ~~Schema-Versionierung~~ — SchemaMigrator mit Registry, Boot-Check, ^SYS.SCHEMA_VERSION
2. ~~Backup/Restore~~ — BackupManager (JSON-Vollbackup mit SHA-256 Checksum)
3. ~~Settings-UI~~ — Datensicherung-Sektion: Backup erstellen + wiederherstellen
4. ~~Boot-Integration~~ — SchemaMigrator.migrateIfNeeded() nach rebuildFromJournal()

### Phase D: Betriebskonzept
- Notfallplan-Dokument
- Papier-Fallback PDF-Generator
- PDF-Export für Behörden

### Phase E: UX-Polish
- Guided Tour
- In-App Hilfe
- Notfall-Modus UI

---

## Fazit

**Technische Basis: Solide.** Event-Sourcing, Audit-Trail, Offline-first — alles da.

**"Software fertig":** Die Kernfunktionen funktionieren. ✅

**"Unternehmenstauglich":** Retention ✅, Migrationspfad ✅, Backup/Restore ✅. Rechtliches fehlt noch. ⚠️

**"App Store ready":** Nein. Datenschutzerklärung und AGB sind Pflicht. ❌

Die gute Nachricht: Die Lücken sind bekannt, priorisiert, und werden systematisch geschlossen.
