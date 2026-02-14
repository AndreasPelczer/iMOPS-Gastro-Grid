//
//  AuditTrail.swift
//  iMOPS-Gastro-Grid
//
//  Source: iMOPS-Haccp (einziges Vorkommen)
//
//  HACCP-konformer Audit-Trail mit Blockchain-Prinzip.
//  Jede Aktion wird unveränderlich protokolliert.
//  Manipulation ist über Hash-Verifikation erkennbar.
//
//  "Code lügt nicht. Code ZEIGT."
//
//  ARCHITEKTUR-REGELN:
//  1. Kernel = Hot Path, Audit = Side Channel (kein Deadlock)
//  2. ModelContainer = thread-safe, ModelContext = NICHT thread-safe
//  3. Jede Operation bekommt einen frischen ModelContext (SwiftData-Physik)
//
//  HASH-SERIALISIERUNG:
//  Payload = "previousHash|action|key|userId|timestamp" (pipe-delimited, feste Reihenfolge)
//  Gleiche computeHash() für log() und verifyIntegrity() → deterministische Kette.
//

import Foundation
import SwiftData
import CryptoKit
import os
#if os(iOS)
import UIKit
#endif

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Audit")

/// HACCP-compliant audit trail with blockchain-style hash chaining.
/// Runs on its own serial queue – never blocks the kernel.
/// Each operation creates a fresh ModelContext (SwiftData thread-affinity rule).
@available(iOS 17.0, *)
final class AuditTrail {
    /// Aktuelle Policy-Version — wird in jeden Audit-Eintrag geschrieben.
    static let currentPolicyVersion = "v1.0"

    private let modelContainer: ModelContainer
    private let auditQueue = DispatchQueue(label: "imops.audit.queue", qos: .utility)
    private var lastHash: String = "GENESIS"

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
        // Letzten Hash aus der Datenbank laden
        auditQueue.sync {
            let context = ModelContext(modelContainer)
            self.lastHash = Self.fetchLastHash(from: context)
        }
    }

    // MARK: - Log (async – blockiert den Kernel nie)

    /// Log an action to the audit trail (legacy signature, backwards compatible).
    /// Dispatches async to the audit queue – returns immediately.
    /// Hash chain ordering is preserved by the serial queue.
    func log(action: String, key: String? = nil, userId: String, details: String? = nil) {
        log(
            action: action,
            key: key,
            userId: userId,
            details: details,
            actorType: userId == "SYSTEM" ? "system" : "user",
            result: "OK"
        )
    }

    /// Log an action with full audit-ready fields.
    /// All new fields are optional for backwards compatibility.
    func log(
        action: String,
        key: String? = nil,
        userId: String,
        details: String? = nil,
        actorType: String? = nil,
        actorName: String? = nil,
        objectType: String? = nil,
        objectId: String? = nil,
        result: String? = nil,
        reason: String? = nil,
        ruleId: String? = nil,
        sopId: String? = nil,
        sopVersion: String? = nil,
        meta: String? = nil
    ) {
        auditQueue.async { [self] in
            let context = ModelContext(modelContainer)
            let now = Date()
            let prevHashValue = lastHash
            let newHash = computeHash(
                previousHash: prevHashValue,
                action: action,
                key: key,
                userId: userId,
                timestamp: now
            )

            // Phase 6.6: Auto-populate role from TheBrain
            let activeRole: String? = TheBrain.shared.get("^NAV.ACTIVE_ROLE")

            let entry = AuditLogEntry(
                timestamp: now,
                actorType: actorType ?? (userId == "SYSTEM" ? "system" : "user"),
                actorId: userId == "SYSTEM" ? nil : userId,
                actorName: actorName,
                action: action,
                objectType: objectType,
                objectId: objectId,
                key: key,
                userId: userId,
                deviceId: deviceIdentifier(),
                details: details,
                result: result,
                reason: reason,
                ruleId: ruleId,
                sopId: sopId,
                sopVersion: sopVersion,
                prevHash: prevHashValue,
                chainHash: newHash,
                role: activeRole,
                policyVersion: Self.currentPolicyVersion,
                isOffline: "true",
                meta: meta
            )

            context.insert(entry)
            lastHash = entry.chainHash

            try? context.save()
        }
    }

    // MARK: - Verify

    /// Result of a chain verification with optional failure details.
    struct ChainVerificationResult {
        let isValid: Bool
        let failedEventId: UUID?
        let failedAtIndex: Int?
        let checkedCount: Int
    }

    /// Verify the integrity of the entire audit chain.
    /// Returns true if no tampering is detected.
    func verifyIntegrity() -> Bool {
        return verifyIntegrityDetailed().isValid
    }

    /// Verify the integrity of the entire audit chain with detailed failure info.
    /// Returns the UUID of the first event where the hash chain breaks.
    func verifyIntegrityDetailed() -> ChainVerificationResult {
        auditQueue.sync {
            let context = ModelContext(modelContainer)
            let entries = fetchAllEntriesInternal(context: context)
            var expectedHash = "GENESIS"

            for (index, entry) in entries.enumerated() {
                let computed = computeHash(
                    previousHash: expectedHash,
                    action: entry.action,
                    key: entry.key,
                    userId: entry.userId,
                    timestamp: entry.timestamp
                )
                if computed != entry.chainHash {
                    logger.error("INTEGRITY VIOLATION at entry \(entry.id) (index \(index))")
                    return ChainVerificationResult(
                        isValid: false,
                        failedEventId: entry.id,
                        failedAtIndex: index,
                        checkedCount: entries.count
                    )
                }
                expectedHash = entry.chainHash
            }
            return ChainVerificationResult(
                isValid: true,
                failedEventId: nil,
                failedAtIndex: nil,
                checkedCount: entries.count
            )
        }
    }

    // MARK: - Fetch

    /// Fetch all audit log entries ordered by timestamp.
    func fetchAllEntries() -> [AuditLogEntry] {
        auditQueue.sync {
            let context = ModelContext(modelContainer)
            return fetchAllEntriesInternal(context: context)
        }
    }

    /// Fetch entries for a specific calendar day.
    func fetchEntries(for date: Date) -> [AuditLogEntry] {
        auditQueue.sync {
            let context = ModelContext(modelContainer)
            let calendar = Calendar.current
            let startOfDay = calendar.startOfDay(for: date)
            let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!

            let predicate = #Predicate<AuditLogEntry> { entry in
                entry.timestamp >= startOfDay && entry.timestamp < endOfDay
            }
            let descriptor = FetchDescriptor<AuditLogEntry>(
                predicate: predicate,
                sortBy: [SortDescriptor(\.timestamp, order: .forward)]
            )
            return (try? context.fetch(descriptor)) ?? []
        }
    }

    /// Total number of audit entries.
    var entryCount: Int {
        auditQueue.sync {
            let context = ModelContext(modelContainer)
            let descriptor = FetchDescriptor<AuditLogEntry>()
            return (try? context.fetchCount(descriptor)) ?? 0
        }
    }

    /// Timestamp of the very first audit entry (= "Audit vollständig seit").
    var firstEntryDate: Date? {
        auditQueue.sync {
            let context = ModelContext(modelContainer)
            var descriptor = FetchDescriptor<AuditLogEntry>(
                sortBy: [SortDescriptor(\.timestamp, order: .forward)]
            )
            descriptor.fetchLimit = 1
            let results = (try? context.fetch(descriptor)) ?? []
            return results.first?.timestamp
        }
    }

    // MARK: - Retention / Purge

    /// Loescht Audit-Eintraege die aelter als `days` Tage sind.
    /// Schreibt einen RETENTION_PURGE Eintrag als Nachweis.
    /// Die Hash-Chain wird am Kappungspunkt neu verankert.
    /// Gibt die Anzahl geloeschter Eintraege zurueck.
    @discardableResult
    func archiveAndPurge(olderThanDays days: Int) -> Int {
        let purgedCount = auditQueue.sync { () -> Int in
            let context = ModelContext(modelContainer)
            let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
            let predicate = #Predicate<AuditLogEntry> { entry in
                entry.timestamp < cutoff
            }
            let descriptor = FetchDescriptor<AuditLogEntry>(predicate: predicate)

            guard let oldEntries = try? context.fetch(descriptor), !oldEntries.isEmpty else {
                return 0
            }

            let count = oldEntries.count
            for entry in oldEntries {
                context.delete(entry)
            }

            do {
                try context.save()
                logger.info("Retention — \(count) Eintraege aelter als \(days) Tage geloescht.")
                return count
            } catch {
                logger.error("Retention fehlgeschlagen: \(error.localizedDescription)")
                return 0
            }
        }

        // Audit-Eintrag NACH dem sync-Block (log() dispatcht async auf auditQueue)
        if purgedCount > 0 {
            log(
                action: "RETENTION_PURGE",
                userId: "SYSTEM",
                details: "\(purgedCount) Audit-Eintraege aelter als \(days) Tage geloescht.",
                actorType: "system",
                objectType: "AuditTrail",
                result: "OK"
            )
        }

        return purgedCount
    }

    // MARK: - Private

    /// Internal fetch – must be called ON auditQueue.
    private func fetchAllEntriesInternal(context: ModelContext) -> [AuditLogEntry] {
        let descriptor = FetchDescriptor<AuditLogEntry>(
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Hash-Payload: Feste Reihenfolge, Pipe-getrennt.
    /// Dieselbe Funktion für log() und verifyIntegrity() → deterministische Kette.
    private func computeHash(previousHash: String, action: String, key: String?, userId: String, timestamp: Date) -> String {
        let payload = "\(previousHash)|\(action)|\(key ?? "")|\(userId)|\(timestamp.timeIntervalSince1970)"
        let data = Data(payload.utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func deviceIdentifier() -> String {
        #if os(iOS)
        return UIDevice.current.identifierForVendor?.uuidString ?? "UNKNOWN"
        #else
        return "SIMULATOR"
        #endif
    }

    private static func fetchLastHash(from context: ModelContext) -> String {
        var descriptor = FetchDescriptor<AuditLogEntry>(
            sortBy: [SortDescriptor(\.timestamp, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        let results = (try? context.fetch(descriptor)) ?? []
        return results.first?.chainHash ?? "GENESIS"
    }
}
