//
//  TheBrain.swift
//  iMOPS-Gastro-Grid
//
//  Kernel 3.0 (Hochzeit Edition)
//  Merged from: iMOPS-Haccp (Kernel 2.0) + test25B (Kernel 1.1)
//
//  Base: iMOPS-Haccp version (superset of test25B)
//  - Thread-safe Storage & Matrix Calculation (both)
//  - Reaktive Meier-Score Überwachung (both)
//  - Service-Fieberkurve (Score-Historie) (both)
//  - TDDA-Update: Mensch-Meier-Formel & Fatigue-Vektor (both)
//  - Event-Sourcing Integration (Journal + Audit) (from iMOPS-Haccp)
//  - Replay / Time-Travel / rebuildFromJournal (from iMOPS-Haccp)
//

import Foundation
import Observation
import os
import SwiftData

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Kernel")

/// Ein präziser Datenpunkt für die Service-Fieberkurve
/// Damit dein Bruder (der Ingenieur) die Last-Verteilung grafisch versteht.
struct MatrixPoint: Identifiable {
    let id = UUID()
    let timestamp: Date
    let score: Int
}

/// ^iMOPS GLOBAL - Die unbestechliche Wahrheit (Kernel)
/// Hinweis für die Brigade:
/// - Wir bleiben beim "MUMPS-Global"-Mapping: [String: Any]
/// - Wir schützen den Zugriff via Serial Queue (Thread-Safety).
/// - NEU: Die Pelczer-Matrix berechnet die Belastung live und schreibt die Historie.
/// - NEU: Jede Mutation erzeugt ein Event für Journal + Audit.
@available(iOS 17.0, *)
@Observable
final class TheBrain {
    static let shared = TheBrain()

    /// Aktuelle Schema-Version des Key-Value-Stores.
    /// Bei jeder Schema-Aenderung (Namespace-Umbenennung, Feld-Migration) hochzaehlen.
    /// SchemaMigrator prueft beim Boot ob Migration noetig ist.
    static let schemaVersion: Int = 1

    /// Der "Global Store" (MUMPS Global)
    /// Hier liegen alle Realitäts-Daten der Brigade.
    private var storage: [String: Any] = [:]

    /// Der "Wachrüttler" für die UI-Synchronisation
    var archiveUpdateTrigger: Int = 0

    /// DIE PELCZER-MATRIX (Meier-Score)
    /// Diese Property ist reaktiv. SwiftUI wird rot, wenn Harry brennt.
    private(set) var meierScore: Int = 0

    /// DAS SERVICE-GEDÄCHTNIS
    /// Speichert die letzten 50 Belastungsänderungen für die Fieberkurve.
    var scoreHistory: [MatrixPoint] = []

    /// Kernel-Lock:
    /// Schützt den Store vor Race-Conditions, wenn am Pass das Chaos ausbricht.
    private let kernelQueue = DispatchQueue(label: "imops.kernel.queue", qos: .userInitiated)

    /// Phase 9: Score-Dirty-Flag — Refresh nur wenn noetig, nicht bei jedem set()
    private var scoreIsDirty = false
    private var scoreRefreshScheduled = false

    // MARK: - Event Sourcing (aus iMOPS-Haccp)

    /// Das Journal: Persistente Event-Historie für Replay und Crash-Recovery
    var journal: Journal?

    /// Der Audit-Trail: Blockchain-Prinzip für Revisionssicherheit
    var auditTrail: AuditTrail?

    /// Der ModelContainer (fuer Backup/Restore Zugriff)
    private(set) var modelContainer: ModelContainer?

    /// Configure TheBrain with persistence layer.
    /// Called once during app boot after SwiftData is initialized.
    /// Journal + AuditTrail get their own queues + ModelContexts (kein Deadlock).
    func configure(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
        self.journal = Journal(modelContainer: modelContainer)
        self.auditTrail = AuditTrail(modelContainer: modelContainer)
        logger.info("Persistence layer configured. Journal + AuditTrail active.")
    }

    // MARK: - Matrix Engine (Internal)

    /// Phase 9: Markiert Score als dirty und plant Refresh (Debounce 0.3s).
    /// Laeuft innerhalb der kernelQueue.
    private func markScoreDirty() {
        scoreIsDirty = true
        guard !scoreRefreshScheduled else { return }
        scoreRefreshScheduled = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.kernelQueue.async {
                guard let self, self.scoreIsDirty else {
                    self?.scoreRefreshScheduled = false
                    return
                }
                self.scoreIsDirty = false
                self.scoreRefreshScheduled = false
                self.refreshMeierScore()
            }
        }
    }

    /// Berechnet die aktuelle kognitive Last.
    /// Läuft innerhalb der kernelQueue, damit nichts korrumpiert.
    private func refreshMeierScore() {
        let allKeys = storage.keys

        // Wir suchen alle offenen Tasks (TDDA: Offene Entropie-Quellen)
        let activeTasks = allKeys.filter {
            $0.hasPrefix("^TASK.") &&
            $0.hasSuffix(".STATUS") &&
            (storage[$0] as? String == "OPEN")
        }

        var totalLoad = 0
        var oldestTimestamp: Double = Date().timeIntervalSince1970

        for key in activeTasks {
            let components = key.components(separatedBy: ".")
            if components.count >= 2 {
                let taskID = components[1]

                // Gewichtung: Standard 10, es sei denn, wir haben spezifisches Gewicht gesetzt
                let weight = storage["^TASK.\(taskID).WEIGHT"] as? Int ?? 10
                totalLoad += weight

                // Zeit-Erfassung für den Ermüdungsfaktor ("Die Suppe lügt nicht")
                let created = storage["^TASK.\(taskID).CREATED"] as? Double ?? Date().timeIntervalSince1970
                if created < oldestTimestamp { oldestTimestamp = created }
            }
        }

        // --- INJEKTION: MENSCH-MEIER-FORMEL ---

        // 1. Ermüdungs-Vektor: Wie lange druckt die älteste Aufgabe?
        let hoursOnClock = (Date().timeIntervalSince1970 - oldestTimestamp) / 3600
        let fatigueFactor = 1.0 + (hoursOnClock / 10.0) // 10% Last-Zuwachs pro Stunde Standzeit

        // 2. Kapazitäts-Check: Wer ist in der Brigade?
        let staffCount = allKeys.filter { $0.hasPrefix("^BRIGADE.") && $0.hasSuffix(".NAME") }.count
        let systemCapacity = Double(max(staffCount, 1) * 20) // Jeder Kopf trägt ca. 20 Units stabil

        // 3. Berechnung der Pelczer-Matrix (MMZ)
        var finalLoad = (Double(totalLoad) / systemCapacity) * fatigueFactor * 100

        // 4. JITTER-LOGIK: Schutz des Individuums ("Joshua-Modus")
        // Wenn der Stress kritisch wird, fügen wir Rauschen hinzu, um Tracking zu verhindern.
        if finalLoad > 80 {
            finalLoad += Double.random(in: -2...5)
        }

        let scoreResult = Int(min(max(finalLoad, 0), 100))

        // Zurück auf den Main-Thread für das UI-Feuerwerk und die Historie
        DispatchQueue.main.async {
            self.meierScore = scoreResult

            // Punkt in die Fieberkurve injizieren
            let newPoint = MatrixPoint(timestamp: Date(), score: scoreResult)
            self.scoreHistory.append(newPoint)

            // Wir begrenzen das Gedächtnis auf 50 Punkte (Performance-Schutz)
            if self.scoreHistory.count > 50 {
                self.scoreHistory.removeFirst()
            }
        }
    }

    // MARK: - Kernel Safety

    /// Minimaler Pfad-Validator:
    /// Ein Global muss mit ^ starten und darf kein "Bullshit-Rauschen" (Leerzeichen) enthalten.
    private func validate(_ path: String) -> Bool {
        guard !path.isEmpty else { return false }
        guard path.hasPrefix("^") else { return false }
        guard !path.contains(" ") else { return false }
        return true
    }

    // MARK: - Phase 9: Sync Operations (fuer kritische Daten)

    /// Synchroner Set — wartet bis das Event im Journal persistiert ist.
    /// Fuer kritische Operationen: Statuswechsel, Verantwortungsuebergabe, Blocker.
    /// Gibt true zurueck wenn die Persistierung erfolgreich war.
    @discardableResult
    func setSync(_ path: String, _ value: Any) -> Bool {
        switch KernelValidator.validatePath(path) {
        case .failure: return false
        case .success: break
        }

        let userId: String = kernelQueue.sync {
            let uid = storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM"
            storage[path] = value
            markScoreDirty()
            return uid
        }

        let journalOk = journal?.appendSync(type: .set, path: path, value: ValueCoder.encode(value), userId: userId) ?? false
        auditTrail?.log(action: "SET_SYNC", key: path, userId: userId, result: journalOk ? "OK" : "JOURNAL_FAIL")
        return journalOk
    }

    /// Flusht alle pending Journal-Writes.
    /// Aufruf z.B. wenn App in den Background geht.
    func flushJournal() {
        journal?.flush()
    }

    /// Boot-Validierung: prueft Journal-Integritaet nach Rebuild.
    func validateBootState() {
        guard let journal = journal else {
            logger.warning("Kein Journal konfiguriert!")
            return
        }

        let health = journal.persistenceHealthCheck()
        let keyCount = kernelQueue.sync { storage.count }

        logger.info("Journal: \(health.count) Events, \(health.gaps) Luecken, letzte Seq: \(health.lastSequence)")
        logger.info("RAM: \(keyCount) Keys nach Rebuild")

        if health.gaps > 0 {
            logger.warning("\(health.gaps) Sequence-Luecken im Journal (moeglicherweise Crash-Verluste)")
            auditTrail?.log(
                action: "BOOT_VALIDATION",
                userId: "SYSTEM",
                details: "Journal hat \(health.gaps) Sequence-Luecken. \(health.count) Events, \(keyCount) RAM-Keys.",
                actorType: "system",
                objectType: "Journal",
                result: "WARNING"
            )
        } else {
            logger.info("Journal-Integritaet OK")
            auditTrail?.log(
                action: "BOOT_VALIDATION",
                userId: "SYSTEM",
                details: "Journal OK. \(health.count) Events → \(keyCount) RAM-Keys.",
                actorType: "system",
                objectType: "Journal",
                result: "OK"
            )
        }

        if journal.failedSaveCount > 0 {
            logger.warning("\(journal.failedSaveCount) fehlgeschlagene Journal-Saves in dieser Session")
        }
    }

    // MARK: - Core Commands (SET / GET / KILL)

    /// Der S-Befehl (Set)
    /// Schreibt Daten und triggert sofort die Matrix-Berechnung.
    /// audit: false unterdrückt Journal/Audit (für Replay, damit kein doppeltes Protokoll entsteht).
    func set(_ path: String, _ value: Any, audit: Bool = true) {
        switch KernelValidator.validatePath(path) {
        case .failure(let violation):
            logger.error("Ungültiger Pfad (SET): \(path) — \(violation.reason)")
            if audit {
                let sop = SOPMapping.enrichWithSOP(ruleId: violation.ruleId)
                auditTrail?.log(
                    action: "SAVE_DENIED",
                    key: path,
                    userId: kernelQueue.sync { storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM" },
                    details: violation.reason,
                    actorType: "system",
                    objectType: "Kernel",
                    result: "DENIED",
                    reason: violation.reason,
                    ruleId: violation.ruleId,
                    sopId: sop.sopId,
                    sopVersion: sop.sopVersion
                )
            }
            return
        case .success:
            break
        }

        let start = DispatchTime.now()

        let userId: String = kernelQueue.sync {
            let uid = storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM"
            storage[path] = value
            markScoreDirty()
            return uid
        }

        let end = DispatchTime.now()
        let nanoTime = end.uptimeNanoseconds - start.uptimeNanoseconds
        logger.debug("\(path) gesetzt in \(nanoTime) ns")

        if audit {
            journal?.append(type: .set, path: path, value: ValueCoder.encode(value), userId: userId)
            auditTrail?.log(action: "SET", key: path, userId: userId, result: "OK")
        }
    }

    /// Der G-Befehl (Get) - Typsicherer Zugriff auf die Wahrheit.
    func get<T>(_ path: String) -> T? {
        switch KernelValidator.validatePath(path) {
        case .failure(let violation):
            logger.error("Ungültiger Pfad (GET): \(path) — \(violation.reason)")
            return nil
        case .success:
            break
        }

        return kernelQueue.sync {
            storage[path] as? T
        }
    }

    /// Der KILL-Befehl (Einzel-Key löschen)
    /// audit: false unterdrückt Journal/Audit (für Replay).
    func kill(_ path: String, audit: Bool = true) {
        switch KernelValidator.validatePath(path) {
        case .failure(let violation):
            logger.error("Ungültiger Pfad (KILL): \(path) — \(violation.reason)")
            if audit {
                let sop = SOPMapping.enrichWithSOP(ruleId: violation.ruleId)
                auditTrail?.log(
                    action: "SAVE_DENIED",
                    key: path,
                    userId: kernelQueue.sync { storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM" },
                    details: violation.reason,
                    actorType: "system",
                    objectType: "Kernel",
                    result: "DENIED",
                    reason: violation.reason,
                    ruleId: violation.ruleId,
                    sopId: sop.sopId,
                    sopVersion: sop.sopVersion
                )
            }
            return
        case .success:
            break
        }

        let userId: String = kernelQueue.sync {
            let uid = storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM"
            storage.removeValue(forKey: path)
            markScoreDirty()
            return uid
        }

        if audit {
            journal?.append(type: .kill, path: path, userId: userId)
            auditTrail?.log(action: "KILL", key: path, userId: userId, result: "OK")
        }
    }

    /// KILL-TREE
    /// Löscht ganze Baumstrukturen (z.B. wenn ein Task komplett erledigt ist).
    /// audit: false unterdrückt Journal/Audit (für Replay).
    func killTree(prefix: String, audit: Bool = true) {
        switch KernelValidator.validatePath(prefix) {
        case .failure(let violation):
            logger.error("Ungültiger Prefix (KILLTREE): \(prefix) — \(violation.reason)")
            if audit {
                let sop = SOPMapping.enrichWithSOP(ruleId: violation.ruleId)
                auditTrail?.log(
                    action: "SAVE_DENIED",
                    key: prefix,
                    userId: kernelQueue.sync { storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM" },
                    details: violation.reason,
                    actorType: "system",
                    objectType: "Kernel",
                    result: "DENIED",
                    reason: violation.reason,
                    ruleId: violation.ruleId,
                    sopId: sop.sopId,
                    sopVersion: sop.sopVersion
                )
            }
            return
        case .success:
            break
        }

        // 28.11.2026 — Punkt(e) am Ende abschneiden.
        //
        // WARUM: BrainPath.task(id, "") liefert "^TASK.{id}." — mit Punkt am Ende.
        // Seit der Praezisierung des Vergleichs in Phase A
        // (key == prefix || key.hasPrefix(prefix + ".")) suchte killTree dann nach
        // "^TASK.{id}.." und loeschte NICHTS. Betroffen waren
        // TaskRepository.completeTask und KernelBridge.removeJob: abgeschlossene
        // Auftraege blieben in ^TASK stehen (die Liste wurde nie kuerzer, der
        // Meier-Score zaehlte sie weiter als offen), und removeJob loeschte gar nichts.
        // Gefunden am 28.11.2026 durch KernelBridgeTests + IdempotenzGateTests.
        var wurzel = prefix
        while wurzel.hasSuffix(".") { wurzel.removeLast() }

        // SICHERUNG: ein Prefix, das nach dem Abschneiden nur noch "^" ist, wuerde den
        // gesamten Kernel loeschen. Das ist nie eine beabsichtigte Operation —
        // dafuer gibt es resetAllData().
        guard wurzel.count > 1 else {
            logger.error("KILLTREE verweigert: '\(prefix)' wuerde den gesamten Kernel loeschen")
            if audit {
                auditTrail?.log(
                    action: "KILLTREE_DENIED",
                    key: prefix,
                    userId: kernelQueue.sync { storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM" },
                    details: "Prefix nach Bereinigung zu kurz",
                    actorType: "system",
                    objectType: "Kernel",
                    result: "DENIED",
                    reason: "Ein Prefix ohne Namensraum wuerde alles loeschen"
                )
            }
            return
        }

        let userId: String = kernelQueue.sync {
            let uid = storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM"
            let keysToRemove = storage.keys.filter { $0 == wurzel || $0.hasPrefix(wurzel + ".") }
            for k in keysToRemove {
                storage.removeValue(forKey: k)
            }
            markScoreDirty()
            return uid
        }

        // Journal und Audit tragen die BEREINIGTE Wurzel, damit ein Replay
        // genau dasselbe loescht wie der Originallauf.
        if audit {
            journal?.append(type: .killTree, path: wurzel, userId: userId)
            auditTrail?.log(action: "KILLTREE", key: wurzel, userId: userId, result: "OK")
        }
    }

    // MARK: - System Reset (Testzeitraum / Admin)

    /// Loescht ALLE Daten aus dem RAM-Store.
    /// Nur fuer den Testzeitraum / Admin-Reset gedacht.
    /// Journal und AuditTrail bleiben intakt (Protokoll der Loeschung).
    func resetAllData() {
        let userId: String = kernelQueue.sync {
            storage["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM"
        }

        let keyCount = kernelQueue.sync {
            let count = storage.count
            storage.removeAll()
            return count
        }

        journal?.append(type: .killTree, path: "^*", value: "SYSTEM_RESET", userId: userId)
        auditTrail?.log(
            action: "SYSTEM_RESET",
            userId: userId,
            details: "\(keyCount) Keys geloescht. Kompletter System-Reset.",
            actorType: "user",
            objectType: "Kernel",
            result: "OK"
        )

        DispatchQueue.main.async {
            self.meierScore = 0
            self.scoreHistory.removeAll()
        }

        logger.info("SYSTEM RESET — \(keyCount) Keys geloescht.")
    }

    // MARK: - Event Replay (aus iMOPS-Haccp)

    /// Apply a single event without generating audit/journal entries.
    /// Used by the Replayer to reconstruct state from history.
    func applyEventForReplay(_ ev: iMOPSEvent) {
        switch ev.eventType {
        case .set:
            guard let encoded = ev.value,
                  let decoded = ValueCoder.decode(encoded) else { return }
            self.set(ev.path, decoded, audit: false)

        case .kill:
            self.kill(ev.path, audit: false)

        case .killTree:
            self.killTree(prefix: ev.path, audit: false)

        case .navGoto:
            guard let v = ev.value else { return }
            self.set("^NAV.LOCATION", v, audit: false)
        }
    }

    /// Rebuild the entire RAM state from the event journal.
    /// Used at boot (crash recovery) or for time-travel.
    ///
    /// "Nach Crash: RAM aus Journal rekonstruieren"
    func rebuildFromJournal(_ events: [iMOPSEvent], mode: ReplayMode = .full) {
        // 1) RAM leeren
        kernelQueue.sync {
            storage.removeAll()
        }

        // 2) Events filtern
        let filtered: [iMOPSEvent] = {
            switch mode {
            case .full: return events
            case .untilDate(let d): return events.filter { $0.ts <= d }
            case .untilEventCount(let n): return Array(events.prefix(max(0, n)))
            }
        }()

        // Phase 9: Nach Sequence sortieren + Integritaet pruefen
        let sorted = filtered.sorted { $0.sequenceNumber < $1.sequenceNumber }
        var gaps = 0
        var skippedDuplicates = 0
        var replayErrors = 0
        var lastSeq = -1
        var seenSequences = Set<Int>()

        // 3) Events der Reihe nach anwenden mit Validierung
        for ev in sorted {
            // Duplikat-Erkennung
            if seenSequences.contains(ev.sequenceNumber) {
                skippedDuplicates += 1
                continue
            }
            seenSequences.insert(ev.sequenceNumber)

            // Luecken-Erkennung
            if lastSeq >= 0 && ev.sequenceNumber != lastSeq + 1 {
                gaps += 1
            }
            lastSeq = ev.sequenceNumber

            // Replay mit Fehlerbehandlung
            let preCount = kernelQueue.sync { storage.count }
            applyEventForReplay(ev)
            let postCount = kernelQueue.sync { storage.count }

            // Bei .set muss sich der Storage veraendert oder gleich bleiben (Overwrite)
            if ev.eventType == .set && postCount < preCount {
                replayErrors += 1
                logger.warning("Unerwarteter Storage-Verlust bei Event #\(ev.sequenceNumber)")
            }
        }

        let keyCount = kernelQueue.sync { storage.count }
        logger.info("Rebuild abgeschlossen. \(sorted.count) Events → \(keyCount) Keys.")
        if gaps > 0 { logger.warning("\(gaps) Sequence-Luecken erkannt.") }
        if skippedDuplicates > 0 { logger.info("\(skippedDuplicates) Duplikate uebersprungen.") }
        if replayErrors > 0 { logger.error("\(replayErrors) Replay-Fehler.") }
    }

    // MARK: - Time-Travel (aus iMOPS-Haccp)

    /// Get a RAMState snapshot at a specific point in time.
    /// Does NOT affect the live storage – purely a read operation.
    func stateAt(date: Date) -> RAMState? {
        guard let journal = journal else { return nil }
        let events = journal.fetchAll()
        let replayer = Replayer()
        return replayer.replay(events: events, mode: .untilDate(date))
    }

    /// Compare two points in time and return the diff.
    /// "Zeig mir den Zustand vor der Beschwerde."
    func diffBetween(dateA: Date, dateB: Date) -> StateDiff? {
        guard let stateA = stateAt(date: dateA),
              let stateB = stateAt(date: dateB) else { return nil }
        return StateDiff.between(old: stateA, new: stateB)
    }

    // MARK: - Inventory / Query

    /// Alle Keys mit bestimmtem Prefix (Thread-safe).
    /// Basis für Store-Abfragen: brain.keys(prefix: "^LIEFERANT.").filter { $0.hasSuffix(".NAME") }
    func keys(prefix: String) -> [String] {
        kernelQueue.sync {
            storage.keys.filter { $0.hasPrefix(prefix) }.sorted()
        }
    }

    /// Inventur: alle Keys (Snapshot für Debugging)
    func allKeys() -> [String] {
        kernelQueue.sync {
            Array(storage.keys)
        }
    }

    // MARK: - Phase 8: Query-API (Ersatz fuer CoreData FetchRequest)

    /// Findet alle eindeutigen Entity-IDs unter einem Namespace.
    /// z.B. entityIDs("^EINSATZ") → ["uuid1", "uuid2", ...]
    /// Extrahiert die ID als zweites Pfad-Segment: ^NAMESPACE.{ID}.field
    func entityIDs(_ namespace: String) -> [String] {
        kernelQueue.sync {
            var ids = Set<String>()
            let prefix = namespace.hasSuffix(".") ? namespace : namespace + "."
            for key in storage.keys where key.hasPrefix(prefix) {
                let rest = String(key.dropFirst(prefix.count))
                if let dotIndex = rest.firstIndex(of: ".") {
                    ids.insert(String(rest[rest.startIndex..<dotIndex]))
                }
            }
            return ids.sorted()
        }
    }

    /// Liest alle Felder einer Entity als Dictionary.
    /// z.B. entityFields("^EINSATZ", id: "uuid1") → ["name": "Mise en Place", "status": "geplant", ...]
    func entityFields(_ namespace: String, id: String) -> [String: Any] {
        let prefix = "\(namespace).\(id)."
        return kernelQueue.sync {
            var fields: [String: Any] = [:]
            for (key, value) in storage where key.hasPrefix(prefix) {
                let field = String(key.dropFirst(prefix.count))
                fields[field] = value
            }
            return fields
        }
    }

    /// Sucht Entities deren Feld einen bestimmten Wert hat.
    /// z.B. findWhere("^EINSATZ", field: "status", equals: "laeuft") → ["uuid1", "uuid3"]
    func findWhere(_ namespace: String, field: String, equals value: String) -> [String] {
        let ids = entityIDs(namespace)
        return ids.filter { id in
            let key = "\(namespace).\(id).\(field)"
            if let stored: String = kernelQueue.sync(execute: { storage[key] as? String }) {
                return stored == value
            }
            return false
        }
    }

    /// Zaehlt Entities unter einem Namespace.
    func entityCount(_ namespace: String) -> Int {
        entityIDs(namespace).count
    }

    // MARK: - Export

    /// Exportiert den gesamten Archiv-Bereich als Text.
    /// Revisionssicherer Snapshot für den Commander.
    func exportLog() -> String {
        let snapshot: [String: Any] = kernelQueue.sync { storage }

        var log = "--- iMOPS HACCP EXPORT ---\n"
        log += "Timestamp: \(Date().description)\n"
        log += "--------------------------\n\n"

        let archiveKeys = snapshot.keys
            .filter { $0.hasPrefix("^ARCHIVE") }
            .sorted()

        for key in archiveKeys {
            log += "\(key): \(snapshot[key] ?? "")\n"
        }

        log += "\n--- ENDE DER ÜBERTRAGUNG ---"

        // Log the export action in audit trail
        auditTrail?.log(action: "EXPORT", userId: snapshot["^NAV.ACTIVE_USER"] as? String ?? "SYSTEM", details: "HACCP Archive Export")

        return log
    }

    /// Holt alle versiegelten IDs aus dem Tresor (^ARCHIVE)
    func getArchiveIDs() -> [String] {
        let snapshot = kernelQueue.sync { storage }
        let archiveKeys = snapshot.keys.filter { $0.hasPrefix("^ARCHIVE") && $0.hasSuffix(".TITLE") }

        return archiveKeys.compactMap { key in
            key.components(separatedBy: ".").dropFirst().first
        }.sorted(by: >)
    }

    func simulateRushHour() {
        logger.debug("Starte Belastungssimulation...")

        // Wir ballern 10 kritische Bons in den Kernel
        for i in 1...10 {
            let id = "STRESS_\(i)"
            set("^TASK.\(id).TITLE", "EXTREM-BON #\(i)")
            set("^TASK.\(id).CREATED", Date().timeIntervalSince1970)
            set("^TASK.\(id).WEIGHT", 15) // Jeder Bon wiegt 15 Punkte
            set("^TASK.\(id).STATUS", "OPEN")
        }

        logger.debug("Simulation abgeschlossen. Aktueller Score: \(self.meierScore)")
    }

    // MARK: - Seed / Boot

    #if DEBUG
    /// Boot-Sequenz: Minimal-Daten + ChefIQ Injektion (nur DEBUG)
    func seed() {
        // 1) Brigade laden (Stamm-Mannschaft)
        set("^BRIGADE.HARRY.NAME", "Harry Meier")
        set("^BRIGADE.HARRY.ROLE", "Gardemanger")
        set("^BRIGADE.LUKAS.NAME", "Lukas")
        set("^BRIGADE.LUKAS.ROLE", "Runner")

        // 2) Den "Smart-Task" 001 vorbereiten
        set("^TASK.001.TITLE", "MATJES WÄSSERN")
        set("^TASK.001.CREATED", Date().timeIntervalSince1970)

        // Zuerst das Gewicht (Kognitive Last) setzen...
        set("^TASK.001.WEIGHT", 5)

        // ...und DANN den Status. Erst jetzt findet die Matrix-Engine
        // den Task UND sein Gewicht gleichzeitig im Speicher.
        set("^TASK.001.STATUS", "OPEN")

        // 3) ChefIQ Zusatz-Infos (HACCP / Medizinische Pins)
        set("^TASK.001.PINS.MEDICAL", "BE: 0.1 | kcal: 145 | ALLERGEN: D")
        set("^TASK.001.PINS.SOP", "Wässerung: 12h bei < 4°C. Wasser 2x wechseln.")
        // Claim B: HACCP-Referenz (CCP/SOP/Grenzwert) für Prüfer-Dokumentation
        set("^TASK.001.HACCP_REF", "CCP-2: Lagertemperatur < 4°C während Wässerung")

        // 4) System-Status Zündung
        set("^SYS.STATUS", "KERNEL ONLINE")

        // --- DER TRICK FÜR DEN LOG ---
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            print("iMOPS-KERNEL: Labor-Seed abgeschlossen. Matrix-Score: \(self.meierScore)")
            print("iMOPS-MATRIX: Harrys Belastung erkannt. System bereit für Service-Druck.")
        }
    }
    #endif
}
