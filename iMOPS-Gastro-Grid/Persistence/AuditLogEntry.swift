//
//  AuditLogEntry.swift
//  iMOPS-Gastro-Grid
//
//  Source: iMOPS-Haccp (einziges Vorkommen)
//
//  Unveränderlicher Audit-Log-Eintrag mit Blockchain-Prinzip.
//  Jeder Eintrag enthält den SHA-256 Hash des vorherigen Eintrags.
//  Manipulation → Hash-Kette bricht → sofort erkennbar.
//
//  Phase 1 Audit-Ready: Schema erweitert um actorType, objectType/objectId,
//  result, reason, ruleId, sopId/sopVersion, prevHash, meta.
//  Phase 6.6: role, policyVersion, isOffline für Audit-Hardening.
//  Alle neuen Felder sind Optional → SwiftData Lightweight Migration.
//

import Foundation
import SwiftData

/// An immutable audit log entry with blockchain-style hash chaining.
/// Extended for IFS Food 8 / FSSC 22000 audit readiness.
@available(iOS 17.0, *)
@Model
class AuditLogEntry {
    var id: UUID
    var timestamp: Date

    // --- Actor ---
    var actorType: String?          // "system" | "user"
    var actorId: String?            // User-ID (nil bei system)
    var actorName: String?          // Anzeigename (optional)

    // --- Action (Legacy: war bisher "action", bleibt kompatibel) ---
    var action: String              // SET, KILL, KILLTREE, LOGIN, EXPORT, SAVE_DENIED,
                                    // INTEGRITY_CHECK, DAY_CLOSE, EXPORT_CREATED, etc.

    // --- Object ---
    var objectType: String?         // Task, Day, Export, AuditChain, etc.
    var objectId: String?           // UUID oder Kernel-Key

    // --- Legacy (kompatibel, wird schrittweise durch objectType/objectId ersetzt) ---
    var key: String?
    var userId: String
    var deviceId: String
    var ipAddress: String?
    var details: String?

    // --- Result ---
    var result: String?             // "OK" | "DENIED" | "FAIL"
    var reason: String?             // Max 120 Zeichen, human-readable

    // --- Regel-Referenz ---
    var ruleId: String?             // z.B. "HACCP-R01", "HACCP-CCP-02"

    // --- SOP-Referenz ---
    var sopId: String?              // z.B. "SOP-03"
    var sopVersion: String?         // z.B. "1.4"

    // --- Hash-Kette ---
    var prevHash: String?           // Hash des vorherigen Events (persistiert für Verifikation)
    var chainHash: String           // SHA-256 chain: H(previous_hash + current_data)
                                    // "hash" ist reserviert (Hashable-Protokoll) → chainHash

    // --- Phase 6.6: Audit-Hardening ---
    var role: String?               // "crew" | "dispatcher" | "director"
    var policyVersion: String?      // z.B. "v1.0"
    var isOffline: String?          // "true" | "false"

    // --- Extras ---
    var meta: String?               // JSON-String für zusätzliche Key-Value-Paare

    init(id: UUID = UUID(),
         timestamp: Date = Date(),
         actorType: String? = nil,
         actorId: String? = nil,
         actorName: String? = nil,
         action: String,
         objectType: String? = nil,
         objectId: String? = nil,
         key: String? = nil,
         userId: String,
         deviceId: String,
         ipAddress: String? = nil,
         details: String? = nil,
         result: String? = nil,
         reason: String? = nil,
         ruleId: String? = nil,
         sopId: String? = nil,
         sopVersion: String? = nil,
         prevHash: String? = nil,
         chainHash: String,
         role: String? = nil,
         policyVersion: String? = nil,
         isOffline: String? = nil,
         meta: String? = nil) {
        self.id = id
        self.timestamp = timestamp
        self.actorType = actorType
        self.actorId = actorId
        self.actorName = actorName
        self.action = action
        self.objectType = objectType
        self.objectId = objectId
        self.key = key
        self.userId = userId
        self.deviceId = deviceId
        self.ipAddress = ipAddress
        self.details = details
        self.result = result
        self.reason = reason
        self.ruleId = ruleId
        self.sopId = sopId
        self.sopVersion = sopVersion
        self.prevHash = prevHash
        self.chainHash = chainHash
        self.role = role
        self.policyVersion = policyVersion
        self.isOffline = isOffline
        self.meta = meta
    }
}
