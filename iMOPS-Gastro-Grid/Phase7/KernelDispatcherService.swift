//
//  KernelDispatcherService.swift
//  iMOPS-Gastro-Grid
//
//  Phase 8: Dispatcher-Service — Kernel-native Version
//
//  Ersetzt DispatcherService.swift (CoreData-basiert).
//  Alle Operationen laufen direkt durch TheBrain.
//  Kein NSManagedObjectContext, kein CoreData.
//
//  "TheBrain ist die Single Source of Truth."
//

import Foundation

@available(iOS 17.0, *)
struct KernelDispatcherService {

    private let brain = TheBrain.shared

    // MARK: - Einsatz erstellen

    @discardableResult
    func einsatzErstellen(
        eventID: String? = nil,
        name: String,
        bereich: String? = nil,
        start: Date? = nil,
        ende: Date? = nil,
        verantwortlicherID: String? = nil,
        dispatcherUserId: String
    ) -> KernelEinsatz {
        let id = UUID().uuidString

        let einsatz = KernelEinsatz(
            id: id,
            name: name,
            bereich: bereich,
            start: start,
            ende: ende,
            statusRaw: EinsatzStatus.geplant.rawValue,
            verantwortlicherID: verantwortlicherID,
            eventID: eventID
        )
        einsatz.save()

        brain.auditTrail?.log(
            action: "EINSATZ_ERSTELLT",
            userId: dispatcherUserId,
            details: "Einsatz: \(name)",
            actorType: "user",
            objectType: "Einsatz",
            objectId: id,
            result: "OK"
        )

        return einsatz
    }

    // MARK: - Arbeitsschritt erstellen

    @discardableResult
    func schrittErstellen(
        einsatzID: String,
        bezeichnung: String,
        anweisung: String? = nil,
        zeitvorgabe: Int = 0,
        level: AnweisungsLevel = .profi,
        ablageort: String? = nil,
        dispatcherUserId: String
    ) -> KernelArbeitsschritt {
        let id = UUID().uuidString

        // Sort-Index: Anzahl bestehender Schritte
        let bestehende = TheBrain.shared.findWhere("^SCHRITT", field: "einsatz", equals: einsatzID)
        let sortIndex = bestehende.count

        let schritt = KernelArbeitsschritt(
            id: id,
            bezeichnung: bezeichnung,
            anweisung: anweisung,
            ablageort: ablageort,
            zeitvorgabe: zeitvorgabe,
            levelRaw: level.rawValue,
            statusRaw: ArbeitsschrittStatus.offen.rawValue,
            sortIndex: sortIndex,
            einsatzID: einsatzID
        )
        schritt.save()

        brain.auditTrail?.log(
            action: "SCHRITT_ERSTELLT",
            userId: dispatcherUserId,
            details: "Schritt: \(bezeichnung), Einsatz: \(einsatzID)",
            actorType: "user",
            objectType: "Arbeitsschritt",
            objectId: id,
            result: "OK"
        )

        return schritt
    }

    // MARK: - MA zuweisen

    @discardableResult
    func mitarbeiterZuweisen(
        schrittID: String,
        employeeID: String,
        dispatcherUserId: String
    ) -> KernelZuordnung {
        let zuordnung = KernelZuordnung(
            schrittID: schrittID,
            employeeID: employeeID,
            statusRaw: ArbeitsschrittStatus.offen.rawValue
        )
        zuordnung.save()

        let maName: String = brain.get("^USER.\(employeeID).name") ?? "?"
        brain.auditTrail?.log(
            action: "MA_ZUGEWIESEN",
            userId: dispatcherUserId,
            details: "MA: \(maName) → Schritt: \(schrittID)",
            actorType: "user",
            objectType: "Zuordnung",
            objectId: "\(schrittID).\(employeeID)",
            result: "OK"
        )

        return zuordnung
    }

    // MARK: - Verantwortlichen setzen

    func verantwortlichenSetzen(
        einsatzID: String,
        employeeID: String,
        dispatcherUserId: String
    ) {
        let bisheriger: String? = brain.get("^EINSATZ.\(einsatzID).verantwortlicher")
        brain.setSync("^EINSATZ.\(einsatzID).verantwortlicher", employeeID)

        let empName: String = brain.get("^USER.\(employeeID).name") ?? "?"
        brain.auditTrail?.log(
            action: "VERANTWORTLICHER_GESETZT",
            userId: dispatcherUserId,
            details: "Einsatz: \(einsatzID), Verantwortlicher: \(empName), Bisheriger: \(bisheriger ?? "keiner")",
            actorType: "user",
            objectType: "Einsatz",
            objectId: einsatzID,
            result: "OK"
        )
    }

    // MARK: - Zuordnung entfernen

    func zuordnungEntfernen(
        schrittID: String,
        employeeID: String,
        dispatcherUserId: String
    ) {
        let maName: String = brain.get("^USER.\(employeeID).name") ?? "?"

        brain.killTree(prefix: "^ZUORDNUNG.\(schrittID).\(employeeID)")

        brain.auditTrail?.log(
            action: "ZUORDNUNG_ENTFERNT",
            userId: dispatcherUserId,
            details: "MA: \(maName) entfernt von Schritt: \(schrittID)",
            actorType: "user",
            objectType: "Zuordnung",
            result: "OK"
        )
    }

    // MARK: - Queries

    /// Alle Einsaetze (sortiert nach Start)
    func alleEinsaetze() -> [KernelEinsatz] {
        KernelEinsatz.loadAll().sorted { ($0.start ?? .distantFuture) < ($1.start ?? .distantFuture) }
    }

    /// Alle Zuordnungen eines Mitarbeiters
    func zuordnungen(fuerEmployeeID employeeID: String) -> [KernelZuordnung] {
        KernelZuordnung.loadForEmployee(employeeID: employeeID)
    }

    /// Alle offenen Blocker
    func offeneBlocker() -> [KernelZuordnung] {
        KernelZuordnung.alleBlockierten()
    }

    /// Anweisungs-Level vorschlagen
    func levelVorschlagen(fuerEmployeeID employeeID: String) -> AnweisungsLevel {
        let erfahrung: Int = brain.get("^USER.\(employeeID).erfahrung") ?? 0
        switch erfahrung {
        case 0: return .einweisung
        case 1...5: return .ausbildung
        default: return .profi
        }
    }
}

// MARK: - KernelStatusManager

@available(iOS 17.0, *)
struct KernelStatusManager {

    private let brain = TheBrain.shared

    /// Auto-Annahme beim Oeffnen
    func schrittGeoeffnet(zuordnung: inout KernelZuordnung, userId: String) {
        zuordnung.autoAnnahme(userId: userId)
        propagiereStatus(schrittID: zuordnung.schrittID)
    }

    /// MA startet
    func schrittStarten(zuordnung: inout KernelZuordnung, userId: String) -> Bool {
        guard zuordnung.starten(userId: userId) else { return false }
        propagiereStatus(schrittID: zuordnung.schrittID)
        return true
    }

    /// MA meldet fertig
    func schrittFertig(zuordnung: inout KernelZuordnung, userId: String) -> Bool {
        guard zuordnung.fertigMelden(userId: userId) else { return false }
        propagiereStatus(schrittID: zuordnung.schrittID)
        return true
    }

    /// MA blockiert
    func schrittBlockieren(zuordnung: inout KernelZuordnung, userId: String, grund: BlockiertGrund, freitext: String? = nil) -> Bool {
        guard zuordnung.blockieren(userId: userId, grund: grund, freitext: freitext) else { return false }
        propagiereStatus(schrittID: zuordnung.schrittID)
        return true
    }

    /// Blocker loesen
    func blockerLoesen(zuordnung: inout KernelZuordnung, userId: String) -> Bool {
        guard zuordnung.blockerLoesen(userId: userId) else { return false }
        propagiereStatus(schrittID: zuordnung.schrittID)
        return true
    }

    // MARK: - Propagation

    /// Propagiert Status: Zuordnung → Schritt → Einsatz
    func propagiereStatus(schrittID: String) {
        guard var schritt = KernelArbeitsschritt.load(id: schrittID) else { return }
        let neuerStatus = schritt.berechneAggregiertenStatus()

        if schritt.status != neuerStatus {
            let alter = schritt.status
            schritt.statusRaw = neuerStatus.rawValue
            schritt.save()

            brain.auditTrail?.log(
                action: "SCHRITT_STATUS_CHANGE",
                userId: "SYSTEM",
                details: "\(schritt.bezeichnung): \(alter.rawValue) → \(neuerStatus.rawValue)",
                actorType: "system",
                objectType: "Arbeitsschritt",
                objectId: schritt.id,
                result: "OK"
            )
        }

        // Einsatz-Status aktualisieren
        guard let einsatzID = schritt.einsatzID,
              var einsatz = KernelEinsatz.load(id: einsatzID) else { return }

        let neuerEinsatzStatus = einsatz.berechneStatus()
        if einsatz.status != neuerEinsatzStatus {
            let alter = einsatz.status
            einsatz.statusRaw = neuerEinsatzStatus.rawValue
            einsatz.save()

            brain.auditTrail?.log(
                action: "EINSATZ_STATUS_CHANGE",
                userId: "SYSTEM",
                details: "\(einsatz.name): \(alter.rawValue) → \(neuerEinsatzStatus.rawValue)",
                actorType: "system",
                objectType: "Einsatz",
                objectId: einsatz.id,
                result: "OK"
            )
        }
    }
}
