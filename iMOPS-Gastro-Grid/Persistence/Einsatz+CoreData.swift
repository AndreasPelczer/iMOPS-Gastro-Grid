//
//  Einsatz+CoreData.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7: Einsatz = operativer Einsatz innerhalb eines Auftrags (Event).
//  Beispiel: "Mise en Place", "Service", "Reinigung"
//
//  Hat genau 1 Verantwortlichen und n Arbeitsschritte.
//

import Foundation
import CoreData

@objc(Einsatz)
public class Einsatz: NSManagedObject {}

extension Einsatz {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Einsatz> {
        return NSFetchRequest<Einsatz>(entityName: "Einsatz")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var name: String?
    @NSManaged public var bereich: String?
    @NSManaged public var start: Date?
    @NSManaged public var ende: Date?
    @NSManaged public var statusRaw: String?
    @NSManaged public var verantwortlicherID: UUID?

    // Relationships
    @NSManaged public var event: Event?
    @NSManaged public var schritte: NSSet?
}

// MARK: Generated accessors for schritte

extension Einsatz {

    @objc(addSchritteObject:)
    @NSManaged public func addToSchritte(_ value: NSManagedObject)

    @objc(removeSchritteObject:)
    @NSManaged public func removeFromSchritte(_ value: NSManagedObject)

    @objc(addSchritte:)
    @NSManaged public func addToSchritte(_ values: NSSet)

    @objc(removeSchritte:)
    @NSManaged public func removeFromSchritte(_ values: NSSet)
}

// MARK: - Phase 7 Convenience

extension Einsatz {

    /// Typed status
    var status: EinsatzStatus {
        get { EinsatzStatus(rawValue: statusRaw ?? "geplant") ?? .geplant }
        set { statusRaw = newValue.rawValue }
    }

    /// Alle Arbeitsschritte als Array
    var schritteArray: [Arbeitsschritt] {
        let set = schritte as? Set<Arbeitsschritt> ?? []
        return set.sorted { ($0.sortIndex) < ($1.sortIndex) }
    }

    /// Aggregierter Status aus Arbeitsschritten berechnen
    func berechneStatus() -> EinsatzStatus {
        let schrittStatusListe = schritteArray.map { $0.schrittStatus }
        let hatBlocker = schritteArray.contains { $0.schrittStatus == .blockiert }
        return EinsatzStatus.berechne(aus: schrittStatusListe, hatBlocker: hatBlocker)
    }

    /// Status neu berechnen und setzen
    func aktualisiereStatus() {
        let neuerStatus = berechneStatus()
        if status != neuerStatus {
            status = neuerStatus
        }
    }

    /// Sync Einsatz-Daten in TheBrain
    func syncToTheBrain() {
        guard let uid = id?.uuidString else { return }
        let brain = TheBrain.shared

        brain.set("^EINSATZ.\(uid).name", name ?? "")
        brain.set("^EINSATZ.\(uid).status", statusRaw ?? "geplant")

        if let eventId = event?.objectID.uriRepresentation().lastPathComponent {
            brain.set("^EINSATZ.\(uid).auftrag", eventId)
        }
        if let vID = verantwortlicherID?.uuidString {
            brain.set("^EINSATZ.\(uid).verantwortlicher", vID)
        }
        if let s = start {
            brain.set("^EINSATZ.\(uid).start", s.timeIntervalSince1970)
        }
        if let e = ende {
            brain.set("^EINSATZ.\(uid).ende", e.timeIntervalSince1970)
        }
    }
}

extension Einsatz: Identifiable {}
