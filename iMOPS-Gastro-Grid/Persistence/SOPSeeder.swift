//
//  SOPSeeder.swift
//  iMOPS-Gastro-Grid
//
//  Phase 3: Seeds default SOP documents on first launch.
//  Only creates SOPs that don't already exist (idempotent).
//

import Foundation
import SwiftData

/// Seeds default SOP documents into the database.
/// Called from TheBrain.configure() — safe to call multiple times.
@available(iOS 17.0, *)
struct SOPSeeder {

    static func seedDefaultSOPs(modelContainer: ModelContainer) {
        let context = ModelContext(modelContainer)

        let defaults: [(sopId: String, title: String, linkedRules: [String])] = [
            ("SOP-TEMP-01",    "Temperaturkontrolle Kühlraum",       [HACCPRule.tempColdStorage, HACCPRule.tempHotHolding]),
            ("SOP-TEMP-02",    "Kerntemperatur Garen",               [HACCPRule.tempCooking]),
            ("SOP-CLEAN-01",   "Reinigung Arbeitsflächen",           [HACCPRule.cleaningInterval]),
            ("SOP-SUPPLY-01",  "Wareneingang Kontrolle",             [HACCPRule.supplierCheck]),
            ("SOP-KERNEL-01",  "Kernel-Pfad Validierung",            [HACCPRule.pathInvalid]),
            ("SOP-TASK-01",    "Task-Erstellung Validierung",        [HACCPRule.taskInvalid, HACCPRule.weightInvalid]),
            ("SOP-ARCHIVE-01", "Archivierung Validierung",           [HACCPRule.archiveInvalid]),
        ]

        var seededCount = 0
        for (sopId, title, rules) in defaults {
            if SOPRegistry.getActiveSOP(sopId: sopId, context: context) == nil {
                let doc = SOPDocument(
                    sopId: sopId,
                    title: title,
                    version: "1.0",
                    status: "active",
                    validFrom: Date(),
                    approvedBy: "System",
                    linkedRules: rules
                )
                context.insert(doc)
                seededCount += 1
            }
        }

        if seededCount > 0 {
            try? context.save()
            print("iMOPS-SOP: \(seededCount) Standard-SOPs angelegt.")
        } else {
            print("iMOPS-SOP: Alle Standard-SOPs bereits vorhanden.")
        }
    }
}
