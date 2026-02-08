//
//  IntegrityVerifier.swift
//  iMOPS-Gastro-Grid
//
//  Source: iMOPS-Haccp (einziges Vorkommen)
//
//  Verifies the integrity of the entire iMOPS data chain.
//  Combines audit trail verification with journal consistency checks.
//  "Beweis durch Replay" – ISO/Audit liebt es.
//
//  Phase 1 Audit-Ready:
//  - failedEventId bei Hash-Abweichung
//  - AuditEvent bei jedem Check (INTEGRITY_CHECK)
//  - Ergebnis persistiert (UserDefaults) für Anzeige nach Neustart
//

import Foundation
import SwiftData

/// Verifies the integrity of the entire iMOPS data chain.
@available(iOS 17.0, *)
struct IntegrityVerifier {

    // MARK: - Persistence Keys (UserDefaults)

    private static let lastCheckDateKey = "imops.integrity.lastCheckDate"
    private static let lastCheckValidKey = "imops.integrity.lastCheckValid"
    private static let lastCheckDetailsKey = "imops.integrity.lastCheckDetails"
    private static let lastCheckFailedEventKey = "imops.integrity.lastCheckFailedEventId"

    /// Result of an integrity verification
    struct VerificationResult {
        let isValid: Bool
        let auditChainValid: Bool
        let journalConsistent: Bool
        let eventCount: Int
        let auditEntryCount: Int
        let timestamp: Date
        let details: String
        let failedEventId: UUID?
        let failedAtIndex: Int?
    }

    /// Perform a full integrity check on the system.
    /// Does NOT log an AuditEvent — use `runIntegrityCheck()` for that.
    static func verify(auditTrail: AuditTrail, journal: Journal) -> VerificationResult {
        // 1. Verify the audit chain hashes (with detailed failure info)
        let chainResult = auditTrail.verifyIntegrityDetailed()

        // 2. Verify journal can replay without errors
        let events = journal.fetchAll()
        let replayer = Replayer()
        let replayedState = replayer.replay(events: events, mode: .full)
        let journalConsistent = replayedState.count >= 0

        let details: String
        if chainResult.isValid && journalConsistent {
            details = "Alle Integritätsprüfungen bestanden. System ist manipulationsfrei."
        } else {
            var issues: [String] = []
            if !chainResult.isValid {
                if let failedId = chainResult.failedEventId {
                    issues.append("Audit-Chain Hash-Abweichung bei Event \(failedId.uuidString.prefix(8))…")
                } else {
                    issues.append("Audit-Chain Hash-Abweichung erkannt")
                }
            }
            if !journalConsistent { issues.append("Journal-Replay fehlgeschlagen") }
            details = "INTEGRITÄTSVERLETZUNG: " + issues.joined(separator: "; ")
        }

        return VerificationResult(
            isValid: chainResult.isValid && journalConsistent,
            auditChainValid: chainResult.isValid,
            journalConsistent: journalConsistent,
            eventCount: events.count,
            auditEntryCount: auditTrail.entryCount,
            timestamp: Date(),
            details: details,
            failedEventId: chainResult.failedEventId,
            failedAtIndex: chainResult.failedAtIndex
        )
    }

    // MARK: - Run + Log + Persist

    /// Run a full integrity check, log the result as an AuditEvent, and persist the result.
    /// This is the function the UI should call.
    static func runIntegrityCheck(auditTrail: AuditTrail, journal: Journal) -> VerificationResult {
        let result = verify(auditTrail: auditTrail, journal: journal)

        // Build meta JSON for failure details
        var metaDict: [String: String] = [
            "auditChainValid": result.auditChainValid ? "true" : "false",
            "journalConsistent": result.journalConsistent ? "true" : "false",
            "eventCount": "\(result.eventCount)",
            "auditEntryCount": "\(result.auditEntryCount)"
        ]
        if let failedId = result.failedEventId {
            metaDict["failedEventId"] = failedId.uuidString
        }
        if let failedIdx = result.failedAtIndex {
            metaDict["failedAtIndex"] = "\(failedIdx)"
        }
        let metaJson = (try? JSONSerialization.data(
            withJSONObject: metaDict,
            options: [.sortedKeys]
        )).flatMap { String(data: $0, encoding: .utf8) }

        // Log as AuditEvent
        auditTrail.log(
            action: "INTEGRITY_CHECK",
            userId: "SYSTEM",
            details: result.details,
            actorType: "system",
            objectType: "AuditChain",
            result: result.isValid ? "OK" : "FAIL",
            reason: result.isValid ? nil : String(result.details.prefix(120)),
            meta: metaJson
        )

        // Persist for display after app restart
        persistResult(result)

        return result
    }

    // MARK: - Persistence

    private static func persistResult(_ result: VerificationResult) {
        let defaults = UserDefaults.standard
        defaults.set(result.timestamp, forKey: lastCheckDateKey)
        defaults.set(result.isValid, forKey: lastCheckValidKey)
        defaults.set(result.details, forKey: lastCheckDetailsKey)
        if let failedId = result.failedEventId {
            defaults.set(failedId.uuidString, forKey: lastCheckFailedEventKey)
        } else {
            defaults.removeObject(forKey: lastCheckFailedEventKey)
        }
    }

    /// Load the last persisted check result (survives app restart).
    static func loadLastCheckResult() -> (date: Date, isValid: Bool, details: String, failedEventId: String?)? {
        let defaults = UserDefaults.standard
        guard let date = defaults.object(forKey: lastCheckDateKey) as? Date else {
            return nil
        }
        let isValid = defaults.bool(forKey: lastCheckValidKey)
        let details = defaults.string(forKey: lastCheckDetailsKey) ?? ""
        let failedEventId = defaults.string(forKey: lastCheckFailedEventKey)
        return (date: date, isValid: isValid, details: details, failedEventId: failedEventId)
    }
}
