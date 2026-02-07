//
//  SOPMapping.swift
//  iMOPS-Gastro-Grid
//
//  Phase 1 Audit-Ready: Mapping von HACCP-Regeln zu SOPs.
//  Kritische AuditEvents können eine SOP-Referenz tragen.
//
//  Die SOP-Referenz bleibt stabil, auch wenn die SOP später archiviert wird,
//  weil sopId + sopVersion als Snapshot im Event gespeichert werden.
//

import Foundation
import SwiftData

/// Maps HACCP rule IDs to their governing SOP documents.
@available(iOS 17.0, *)
struct SOPMapping {

    /// Static mapping: ruleId → (sopId, defaultVersion)
    /// Falls die SOPRegistry eine aktive Version hat, wird die bevorzugt.
    /// Sonst wird die defaultVersion als Fallback verwendet.
    private static let ruleToSOP: [String: (sopId: String, defaultVersion: String)] = [
        HACCPRule.pathInvalid:      (sopId: "SOP-KERNEL-01", defaultVersion: "1.0"),
        HACCPRule.taskInvalid:      (sopId: "SOP-TASK-01", defaultVersion: "1.0"),
        HACCPRule.weightInvalid:    (sopId: "SOP-TASK-01", defaultVersion: "1.0"),
        HACCPRule.archiveInvalid:   (sopId: "SOP-ARCHIVE-01", defaultVersion: "1.0"),
        HACCPRule.tempColdStorage:  (sopId: "SOP-TEMP-01", defaultVersion: "1.0"),
        HACCPRule.tempHotHolding:   (sopId: "SOP-TEMP-01", defaultVersion: "1.0"),
        HACCPRule.tempCooking:      (sopId: "SOP-TEMP-02", defaultVersion: "1.0"),
        HACCPRule.cleaningInterval: (sopId: "SOP-CLEAN-01", defaultVersion: "1.0"),
        HACCPRule.supplierCheck:    (sopId: "SOP-SUPPLY-01", defaultVersion: "1.0"),
    ]

    /// Resolve the SOP reference for a given ruleId.
    /// Phase 3: First tries linkedRules lookup, then static mapping, then fallback.
    static func resolve(ruleId: String, context: ModelContext? = nil) -> (sopId: String, sopVersion: String)? {
        // 1. Try linkedRules-based lookup (Phase 3: dynamic, follows SOPDocument.linkedRules)
        if let ctx = context,
           let linkedSOP = SOPRegistry.getSOPForRule(ruleId: ruleId, context: ctx) {
            return (sopId: linkedSOP.sopId, sopVersion: linkedSOP.version)
        }

        // 2. Try static mapping → live registry
        guard let mapping = ruleToSOP[ruleId] else { return nil }

        if let ctx = context,
           let activeSOP = SOPRegistry.getActiveSOP(sopId: mapping.sopId, context: ctx) {
            return (sopId: activeSOP.sopId, sopVersion: activeSOP.version)
        }

        // 3. Fallback to static default
        return (sopId: mapping.sopId, sopVersion: mapping.defaultVersion)
    }

    /// Convenience: enrich an AuditTrail log call with SOP info based on ruleId.
    /// Returns the resolved sopId and sopVersion (or nil if no mapping exists).
    static func enrichWithSOP(ruleId: String?, context: ModelContext? = nil) -> (sopId: String?, sopVersion: String?) {
        guard let ruleId = ruleId else { return (nil, nil) }
        guard let resolved = resolve(ruleId: ruleId, context: context) else { return (nil, nil) }
        return (resolved.sopId, resolved.sopVersion)
    }
}
