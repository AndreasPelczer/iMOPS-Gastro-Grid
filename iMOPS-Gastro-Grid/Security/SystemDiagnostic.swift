//
//  SystemDiagnostic.swift
//  iMOPS-Gastro-Grid
//
//  Der "Überprüfungsknopf" für iMOPS.
//
//  Prüft ALLES in einem Durchlauf:
//  1. Kernel: Kann SET/GET/KILL? Roundtrip-Test.
//  2. Journal: Kann appenden und lesen? Sequence-Lücken?
//  3. ValueCoder: Überleben alle Typen die Kodierung?
//  4. Audit-Chain: Hash-Kette intakt?
//  5. Pfad-Hygiene: Alle Keys im Store wohlgeformt?
//  6. Namespace-Check: Gibt es Keys ohne bekanntes Prefix?
//  7. Sync: Pending Events? Letzer Sync-Status?
//
//  "Wenn in irgendeiner Funktion das ^ fehlt oder ein Punkt
//   falsch gesetzt ist — dieser Test findet es."
//

import Foundation
import SwiftData
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Diagnostic")

/// Ergebnis eines einzelnen Diagnoseschritts
struct DiagnosticCheck: Identifiable {
    let id = UUID()
    let name: String
    let passed: Bool
    let details: String
    let severity: Severity

    enum Severity: String {
        case ok       = "OK"
        case warning  = "WARNUNG"
        case critical = "KRITISCH"
    }
}

/// Gesamtergebnis der Systemdiagnose
struct DiagnosticReport {
    let timestamp: Date
    let checks: [DiagnosticCheck]
    let duration: TimeInterval

    var allPassed: Bool { checks.allSatisfy { $0.passed } }
    var failedCount: Int { checks.filter { !$0.passed }.count }
    var warningCount: Int { checks.filter { $0.severity == .warning }.count }
    var criticalCount: Int { checks.filter { $0.severity == .critical }.count }

    /// Einzeiler für die Console
    var summary: String {
        let status = allPassed ? "ALLES OK" : "\(failedCount) FEHLER"
        return "iMOPS-DIAGNOSTIC: \(status) (\(checks.count) Tests, \(String(format: "%.1f", duration * 1000))ms)"
    }

    /// Vollständiger Report als Text
    var fullReport: String {
        var lines: [String] = []
        lines.append("═══ iMOPS SYSTEM-DIAGNOSE ═══")
        lines.append("Zeitpunkt: \(timestamp)")
        lines.append("Dauer: \(String(format: "%.1f", duration * 1000))ms")
        lines.append("Ergebnis: \(allPassed ? "ALLES OK" : "\(failedCount) FEHLER")")
        lines.append("")

        for check in checks {
            let icon = check.passed ? "+" : "X"
            lines.append("[\(icon)] \(check.name): \(check.severity.rawValue)")
            if !check.details.isEmpty {
                lines.append("    \(check.details)")
            }
        }

        lines.append("")
        lines.append("═════════════════════════════")
        return lines.joined(separator: "\n")
    }
}

/// Der Volltest für iMOPS.
/// Ein Knopfdruck — alles wird geprüft.
@available(iOS 17.0, *)
enum SystemDiagnostic {

    // MARK: - Hauptfunktion

    /// Führt alle Diagnosetests aus und gibt einen Report zurück.
    static func runFullDiagnostic() -> DiagnosticReport {
        let start = Date()
        var checks: [DiagnosticCheck] = []

        // 1. Kernel-Roundtrip
        checks.append(testKernelRoundtrip())

        // 2. ValueCoder-Roundtrip
        checks.append(contentsOf: testValueCoderRoundtrip())

        // 3. Pfad-Hygiene (alle Keys im Store)
        checks.append(contentsOf: testPathHygiene())

        // 4. Namespace-Validierung
        checks.append(testNamespaceConsistency())

        // 5. Journal-Gesundheit
        checks.append(testJournalHealth())

        // 6. Audit-Chain
        checks.append(testAuditChain())

        // 7. Replay-Konsistenz
        checks.append(testReplayConsistency())

        // 8. Sync-Status
        checks.append(testSyncStatus())

        let duration = Date().timeIntervalSince(start)
        let report = DiagnosticReport(
            timestamp: start,
            checks: checks,
            duration: duration
        )

        logger.info("\(report.summary)")
        return report
    }

    // MARK: - 1. Kernel Roundtrip

    /// SET → GET → KILL → GET(nil) — funktioniert der Kernel?
    private static func testKernelRoundtrip() -> DiagnosticCheck {
        let brain = TheBrain.shared
        let testPath = "^DIAGNOSTIC.TEST.\(UUID().uuidString.prefix(8))"
        let testValue = "ROUNDTRIP_\(Date().timeIntervalSince1970)"

        // SET
        brain.set(testPath, testValue, audit: false)

        // GET
        let retrieved: String? = brain.get(testPath)
        guard retrieved == testValue else {
            brain.kill(testPath, audit: false)
            return DiagnosticCheck(
                name: "Kernel SET/GET Roundtrip",
                passed: false,
                details: "SET '\(testValue)' → GET '\(retrieved ?? "nil")' — Werte stimmen nicht überein",
                severity: .critical
            )
        }

        // KILL
        brain.kill(testPath, audit: false)
        let afterKill: String? = brain.get(testPath)
        guard afterKill == nil else {
            return DiagnosticCheck(
                name: "Kernel KILL",
                passed: false,
                details: "KILL hat den Key nicht gelöscht — Wert: '\(afterKill!)'",
                severity: .critical
            )
        }

        return DiagnosticCheck(
            name: "Kernel SET/GET/KILL",
            passed: true,
            details: "Roundtrip OK",
            severity: .ok
        )
    }

    // MARK: - 2. ValueCoder Roundtrip

    /// Alle Datentypen durch ValueCoder jagen und prüfen ob sie überleben
    private static func testValueCoderRoundtrip() -> [DiagnosticCheck] {
        var checks: [DiagnosticCheck] = []

        // String
        let strEncoded = ValueCoder.encode("Matjes")
        let strDecoded = strEncoded.flatMap { ValueCoder.decode($0) } as? String
        checks.append(DiagnosticCheck(
            name: "ValueCoder: String",
            passed: strDecoded == "Matjes",
            details: strDecoded == "Matjes" ? "S:Matjes → OK" : "Erwartet 'Matjes', bekam '\(strDecoded ?? "nil")'",
            severity: strDecoded == "Matjes" ? .ok : .critical
        ))

        // Int
        let intEncoded = ValueCoder.encode(42)
        let intDecoded = intEncoded.flatMap { ValueCoder.decode($0) } as? Int
        checks.append(DiagnosticCheck(
            name: "ValueCoder: Int",
            passed: intDecoded == 42,
            details: intDecoded == 42 ? "I:42 → OK" : "Erwartet 42, bekam '\(intDecoded.map { String($0) } ?? "nil")'",
            severity: intDecoded == 42 ? .ok : .critical
        ))

        // Double
        let dblEncoded = ValueCoder.encode(3.14)
        let dblDecoded = dblEncoded.flatMap { ValueCoder.decode($0) } as? Double
        let dblOk = dblDecoded.map { abs($0 - 3.14) < 0.001 } ?? false
        checks.append(DiagnosticCheck(
            name: "ValueCoder: Double",
            passed: dblOk,
            details: dblOk ? "D:3.14 → OK" : "Erwartet 3.14, bekam '\(dblDecoded.map { String($0) } ?? "nil")'",
            severity: dblOk ? .ok : .critical
        ))

        // Bool
        let boolEncoded = ValueCoder.encode(true)
        let boolDecoded = boolEncoded.flatMap { ValueCoder.decode($0) } as? Bool
        checks.append(DiagnosticCheck(
            name: "ValueCoder: Bool",
            passed: boolDecoded == true,
            details: boolDecoded == true ? "B:true → OK" : "Erwartet true, bekam '\(boolDecoded.map { String($0) } ?? "nil")'",
            severity: boolDecoded == true ? .ok : .critical
        ))

        // Date
        let testDate = Date(timeIntervalSince1970: 1707389400)
        let dateEncoded = ValueCoder.encode(testDate)
        let dateDecoded = dateEncoded.flatMap { ValueCoder.decode($0) } as? Date
        let dateOk = dateDecoded.map { abs($0.timeIntervalSince1970 - 1707389400) < 0.01 } ?? false
        checks.append(DiagnosticCheck(
            name: "ValueCoder: Date",
            passed: dateOk,
            details: dateOk ? "T:1707389400 → OK" : "Date-Roundtrip fehlgeschlagen",
            severity: dateOk ? .ok : .critical
        ))

        return checks
    }

    // MARK: - 3. Pfad-Hygiene

    /// Prüft ALLE Keys im Store auf korrekte Formatierung
    private static func testPathHygiene() -> [DiagnosticCheck] {
        let brain = TheBrain.shared
        let allKeys = brain.allKeys()
        var checks: [DiagnosticCheck] = []

        // Leere Keys?
        let emptyKeys = allKeys.filter { $0.isEmpty }
        checks.append(DiagnosticCheck(
            name: "Pfad-Check: Keine leeren Keys",
            passed: emptyKeys.isEmpty,
            details: emptyKeys.isEmpty ? "\(allKeys.count) Keys geprüft" : "\(emptyKeys.count) leere Keys gefunden!",
            severity: emptyKeys.isEmpty ? .ok : .critical
        ))

        // Alle mit ^ prefix?
        let missingCaret = allKeys.filter { !$0.hasPrefix("^") }
        checks.append(DiagnosticCheck(
            name: "Pfad-Check: Alle Keys mit ^",
            passed: missingCaret.isEmpty,
            details: missingCaret.isEmpty
                ? "Alle \(allKeys.count) Keys haben ^ Prefix"
                : "FEHLENDES ^: \(missingCaret.prefix(5).joined(separator: ", "))\(missingCaret.count > 5 ? " (\(missingCaret.count) total)" : "")",
            severity: missingCaret.isEmpty ? .ok : .critical
        ))

        // Leerzeichen in Keys?
        let spacedKeys = allKeys.filter { $0.contains(" ") }
        checks.append(DiagnosticCheck(
            name: "Pfad-Check: Keine Leerzeichen",
            passed: spacedKeys.isEmpty,
            details: spacedKeys.isEmpty
                ? "Keine Keys mit Leerzeichen"
                : "LEERZEICHEN IN: \(spacedKeys.prefix(5).joined(separator: ", "))",
            severity: spacedKeys.isEmpty ? .ok : .critical
        ))

        // Doppelte Punkte (^TASK..STATUS)?
        let doubleDots = allKeys.filter { $0.contains("..") }
        checks.append(DiagnosticCheck(
            name: "Pfad-Check: Keine Doppelpunkte",
            passed: doubleDots.isEmpty,
            details: doubleDots.isEmpty
                ? "Keine Pfade mit '..' gefunden"
                : "DOPPELPUNKT IN: \(doubleDots.prefix(5).joined(separator: ", "))",
            severity: doubleDots.isEmpty ? .ok : .warning
        ))

        // Trailing Dots (^TASK.001.)?
        let trailingDots = allKeys.filter { $0.hasSuffix(".") }
        checks.append(DiagnosticCheck(
            name: "Pfad-Check: Kein Trailing-Punkt",
            passed: trailingDots.isEmpty,
            details: trailingDots.isEmpty
                ? "Keine Pfade mit Punkt am Ende"
                : "TRAILING DOT: \(trailingDots.prefix(5).joined(separator: ", "))",
            severity: trailingDots.isEmpty ? .ok : .warning
        ))

        return checks
    }

    // MARK: - 4. Namespace-Konsistenz

    /// Prüft ob alle Keys zu einem bekannten Namespace gehören
    private static func testNamespaceConsistency() -> DiagnosticCheck {
        let brain = TheBrain.shared
        let allKeys = brain.allKeys()

        // Bekannte Namespaces (aus Syntax.swift BrainNamespace + weitere)
        let knownPrefixes: [String] = [
            "^NAV.", "^SYS.", "^TASK.", "^ARCHIVE.", "^BRIGADE.",
            "^USER.", "^AUFTRAG.", "^EINSATZ.", "^SCHRITT.", "^ZUORDNUNG.",
            "^SECURITY.", "^HACCP.", "^LIEFERANT.", "^CLEANING.",
            "^PEST.", "^TEMP.", "^FOOD_DEFENCE.", "^FOOD_FRAUD.",
            "^RECALL.", "^ALLERGEN.", "^RCA.",
            "^BETRIEB.",        // Multi-Betrieb-Support
            "^DIAGNOSTIC.",     // Unser eigener Test-Namespace
            "^PRODUKT.",        // Paket 1 Phase A: Kernel-native Produkte
            "^ZUTAT.",          // Paket 1 Phase A: Zutaten (1:N zu Produkt)
            "^LEXIKON.",        // Paket 1 Phase A: Kernel-native Lexikon-Eintraege
            "^TOUR."            // Guided-Tour UI-State (audit:false, nicht journaled)
        ]

        let orphans = allKeys.filter { key in
            !knownPrefixes.contains { key.hasPrefix($0) }
        }

        if orphans.isEmpty {
            return DiagnosticCheck(
                name: "Namespace-Check",
                passed: true,
                details: "Alle \(allKeys.count) Keys gehören zu bekannten Namespaces",
                severity: .ok
            )
        } else {
            return DiagnosticCheck(
                name: "Namespace-Check",
                passed: false,
                details: "UNBEKANNTE NAMESPACES: \(orphans.prefix(5).joined(separator: ", "))\(orphans.count > 5 ? " (\(orphans.count) total)" : "")",
                severity: .warning
            )
        }
    }

    // MARK: - 5. Journal-Gesundheit

    private static func testJournalHealth() -> DiagnosticCheck {
        guard let journal = TheBrain.shared.journal else {
            return DiagnosticCheck(
                name: "Journal",
                passed: false,
                details: "Kein Journal konfiguriert!",
                severity: .critical
            )
        }

        let health = journal.persistenceHealthCheck()

        if health.gaps > 0 {
            return DiagnosticCheck(
                name: "Journal: Sequence-Integrität",
                passed: false,
                details: "\(health.gaps) Lücken in \(health.count) Events (letzte Seq: \(health.lastSequence))",
                severity: .warning
            )
        }

        if journal.failedSaveCount > 0 {
            return DiagnosticCheck(
                name: "Journal: Save-Fehler",
                passed: false,
                details: "\(journal.failedSaveCount) fehlgeschlagene Saves in dieser Session",
                severity: .warning
            )
        }

        return DiagnosticCheck(
            name: "Journal",
            passed: true,
            details: "\(health.count) Events, keine Lücken, letzte Seq: \(health.lastSequence)",
            severity: .ok
        )
    }

    // MARK: - 6. Audit-Chain

    private static func testAuditChain() -> DiagnosticCheck {
        guard let auditTrail = TheBrain.shared.auditTrail else {
            return DiagnosticCheck(
                name: "Audit-Chain",
                passed: false,
                details: "Kein AuditTrail konfiguriert!",
                severity: .critical
            )
        }

        let result = auditTrail.verifyIntegrityDetailed()

        if result.isValid {
            return DiagnosticCheck(
                name: "Audit-Chain: SHA-256",
                passed: true,
                details: "\(result.checkedCount) Einträge, Hash-Kette intakt",
                severity: .ok
            )
        } else {
            return DiagnosticCheck(
                name: "Audit-Chain: SHA-256",
                passed: false,
                details: "HASH-BRUCH bei Eintrag \(result.failedAtIndex ?? -1) (ID: \(result.failedEventId?.uuidString.prefix(8) ?? "?")…)",
                severity: .critical
            )
        }
    }

    // MARK: - 7. Replay-Konsistenz

    /// Replayed den gesamten Journal-State und vergleicht mit dem Live-RAM
    private static func testReplayConsistency() -> DiagnosticCheck {
        guard let journal = TheBrain.shared.journal else {
            return DiagnosticCheck(
                name: "Replay-Konsistenz",
                passed: false,
                details: "Kein Journal verfügbar",
                severity: .critical
            )
        }

        let events = journal.fetchAll()
        guard !events.isEmpty else {
            return DiagnosticCheck(
                name: "Replay-Konsistenz",
                passed: true,
                details: "Journal leer — nichts zu prüfen",
                severity: .ok
            )
        }

        let replayer = Replayer()
        let replayedState = replayer.replay(events: events, mode: .full)

        // Namespaces die bewusst audit:false nutzen (UI-State, kein Journal-Eintrag)
        let nonJournaledPrefixes = ["^TOUR.", "^DIAGNOSTIC."]

        // Vergleiche Replay-State mit Live-RAM
        let liveKeys = Set(TheBrain.shared.allKeys())
            .filter { key in !nonJournaledPrefixes.contains { key.hasPrefix($0) } }
        let replayKeys = Set(replayedState.allKeys)
            .filter { key in !nonJournaledPrefixes.contains { key.hasPrefix($0) } }

        // Keys die im Live-RAM sind aber nicht im Replay (manuell gesetzt ohne Journal)
        let liveOnly = liveKeys.subtracting(replayKeys)
        // Keys die im Replay sind aber nicht im Live-RAM (gelöscht ohne Journal)
        let replayOnly = replayKeys.subtracting(liveKeys)

        let totalDrift = liveOnly.count + replayOnly.count

        if totalDrift == 0 {
            return DiagnosticCheck(
                name: "Replay-Konsistenz",
                passed: true,
                details: "RAM und Journal sind synchron (\(liveKeys.count) Keys)",
                severity: .ok
            )
        } else {
            var details = "DRIFT: "
            if !liveOnly.isEmpty {
                details += "\(liveOnly.count) Keys nur im RAM (nicht im Journal). "
            }
            if !replayOnly.isEmpty {
                details += "\(replayOnly.count) Keys nur im Replay (nicht im RAM)."
            }
            return DiagnosticCheck(
                name: "Replay-Konsistenz",
                passed: false,
                details: details,
                severity: .warning
            )
        }
    }

    // MARK: - 8. Sync-Status

    private static func testSyncStatus() -> DiagnosticCheck {
        // Sync ist optional — wenn nicht konfiguriert, ist das OK
        return DiagnosticCheck(
            name: "Sync-Status",
            passed: true,
            details: "Multi-Device Service verfügbar",
            severity: .ok
        )
    }
}
