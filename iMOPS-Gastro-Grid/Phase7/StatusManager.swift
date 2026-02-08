//
//  StatusManager.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.4: Zentrale Status-Verwaltung.
//
//  Verantwortlich fuer:
//  - Status-Propagation (Zuordnung → Schritt → Einsatz)
//  - Auto-Annahme beim Oeffnen eines Schritts
//  - Validierung von Status-Uebergaengen
//  - AuditTrail-Integration
//
//  "Jeder Statuswechsel = pruefbarer Datensatz"
//

import Foundation
import CoreData

@available(iOS 17.0, *)
struct StatusManager {

    private let context: NSManagedObjectContext
    private let brain = TheBrain.shared

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    // MARK: - Auto-Annahme (7.4)

    /// Wird aufgerufen wenn ein MA seinen Schritt oeffnet / anschaut.
    /// Setzt "angenommen" automatisch — kein Extra-Tap fuer Profis.
    func schrittGeoeffnet(zuordnung: Zuordnung, userId: String) {
        zuordnung.autoAnnahme(userId: userId)
        propagiereStatus(zuordnung: zuordnung)
    }

    // MARK: - MA-Aktionen

    /// MA startet Arbeit am Schritt
    func schrittStarten(zuordnung: Zuordnung, userId: String) -> Bool {
        guard zuordnung.starten(userId: userId) else { return false }
        propagiereStatus(zuordnung: zuordnung)
        return true
    }

    /// MA meldet Schritt als fertig
    func schrittFertig(zuordnung: Zuordnung, userId: String) -> Bool {
        guard zuordnung.fertigMelden(userId: userId) else { return false }
        propagiereStatus(zuordnung: zuordnung)
        return true
    }

    /// MA blockiert Schritt (Grund ist Pflicht!)
    func schrittBlockieren(
        zuordnung: Zuordnung,
        userId: String,
        grund: BlockiertGrund,
        freitext: String? = nil
    ) -> Bool {
        guard zuordnung.blockieren(userId: userId, grund: grund, freitext: freitext) else { return false }
        propagiereStatus(zuordnung: zuordnung)
        return true
    }

    /// Blocker aufloesen
    func blockerLoesen(zuordnung: Zuordnung, userId: String) -> Bool {
        guard zuordnung.blockerLoesen(userId: userId) else { return false }
        propagiereStatus(zuordnung: zuordnung)
        return true
    }

    // MARK: - Status-Propagation

    /// Propagiert Status-Aenderungen nach oben:
    /// Zuordnung → Arbeitsschritt → Einsatz
    func propagiereStatus(zuordnung: Zuordnung) {
        // 1. Schritt-Status aktualisieren
        guard let schritt = zuordnung.schritt else { return }
        let neuerSchrittStatus = schritt.berechneAggregiertenStatus()

        if schritt.schrittStatus != neuerSchrittStatus {
            let alter = schritt.schrittStatus
            schritt.schrittStatus = neuerSchrittStatus
            schritt.syncToTheBrain()

            brain.auditTrail?.log(
                action: "SCHRITT_STATUS_CHANGE",
                userId: zuordnung.employee?.id?.uuidString ?? "SYSTEM",
                details: "\(schritt.bezeichnung ?? "?"): \(alter.rawValue) → \(neuerSchrittStatus.rawValue)",
                actorType: "system",
                objectType: "Arbeitsschritt",
                objectId: schritt.id?.uuidString,
                result: "OK"
            )
        }

        // 2. Einsatz-Status aktualisieren
        guard let einsatz = schritt.einsatz else { return }
        let neuerEinsatzStatus = einsatz.berechneStatus()

        if einsatz.status != neuerEinsatzStatus {
            let alter = einsatz.status
            einsatz.status = neuerEinsatzStatus
            einsatz.syncToTheBrain()

            brain.auditTrail?.log(
                action: "EINSATZ_STATUS_CHANGE",
                userId: "SYSTEM",
                details: "\(einsatz.name ?? "?"): \(alter.rawValue) → \(neuerEinsatzStatus.rawValue)",
                actorType: "system",
                objectType: "Einsatz",
                objectId: einsatz.id?.uuidString,
                result: "OK"
            )
        }
    }

    // MARK: - Speichern

    func speichern() throws {
        guard context.hasChanges else { return }
        try context.save()
    }
}
