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
#if os(iOS)
import UIKit
#endif

// MARK: - Enums

/// Actor type for audit events.
enum ActorType: String {
    case system = "system"
    case user = "user"
}

/// Result classification for audit events.
enum AuditResult: String {
    case ok = "OK"
    case denied = "DENIED"
    case fail = "FAIL"
}

/// HACCP-compliant audit trail with blockchain-style hash chaining.
/// Runs on its own serial queue – never blocks the kernel.
/// Each operation creates a fresh ModelContext (SwiftData thread-affinity rule).
@available(iOS 17.0, *)
final class AuditTrail {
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
            actorType: userId == "SYSTEM" ? .system : .user,
            result: .ok
        )
    }

    /// Log an action with full audit-ready fields (Phase 2: typed enums).
    /// reason is auto-truncated to 120 chars, ruleId format is validated.
    func log(
        action: String,
        key: String? = nil,
        userId: String,
        details: String? = nil,
        actorType: ActorType = .system,
        actorName: String? = nil,
        objectType: String? = nil,
        objectId: String? = nil,
        result: AuditResult = .ok,
        reason: String? = nil,
        ruleId: String? = nil,
        sopId: String? = nil,
        sopVersion: String? = nil,
        meta: String? = nil
    ) {
        // Truncate reason to 120 chars
        let truncatedReason = reason.map { String($0.prefix(120)) }

        // Validate ruleId format (warn but don't block)
        if let ruleId = ruleId, !KernelValidator.isValidRuleIdFormat(ruleId) {
            print("iMOPS-AUDIT: WARNING — ruleId '\(ruleId)' does not match expected format")
        }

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

            let entry = AuditLogEntry(
                timestamp: now,
                actorType: actorType.rawValue,
                actorId: userId == "SYSTEM" ? nil : userId,
                actorName: actorName,
                action: action,
                objectType: objectType,
                objectId: objectId,
                key: key,
                userId: userId,
                deviceId: deviceIdentifier(),
                details: details,
                result: result.rawValue,
                reason: truncatedReason,
                ruleId: ruleId,
                sopId: sopId,
                sopVersion: sopVersion,
                prevHash: prevHashValue,
                chainHash: newHash,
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
                    print("iMOPS-AUDIT: INTEGRITY VIOLATION at entry \(entry.id) (index \(index))")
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
