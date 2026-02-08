//
//  Arbeitsschritt+CoreData.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7: Arbeitsschritt = einzelner Arbeitsschritt innerhalb eines Einsatzes.
//  Beispiel: "Gemuese schneiden", "Suppe kochen", "Anrichten"
//
//  Hat 1..n Zuordnungen (MA-Zuweisungen).
//

import Foundation
import CoreData

@objc(Arbeitsschritt)
public class Arbeitsschritt: NSManagedObject {}

extension Arbeitsschritt {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Arbeitsschritt> {
        return NSFetchRequest<Arbeitsschritt>(entityName: "Arbeitsschritt")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var bezeichnung: String?
    @NSManaged public var anweisung: String?
    @NSManaged public var ablageort: String?
    @NSManaged public var zeitvorgabe: Int16          // Minuten
    @NSManaged public var levelRaw: String?
    @NSManaged public var statusRaw: String?
    @NSManaged public var sortIndex: Int16

    // Relationships
    @NSManaged public var einsatz: Einsatz?
    @NSManaged public var zuordnungen: NSSet?
}

// MARK: Generated accessors for zuordnungen

extension Arbeitsschritt {

    @objc(addZuordnungenObject:)
    @NSManaged public func addToZuordnungen(_ value: NSManagedObject)

    @objc(removeZuordnungenObject:)
    @NSManaged public func removeFromZuordnungen(_ value: NSManagedObject)

    @objc(addZuordnungen:)
    @NSManaged public func addToZuordnungen(_ values: NSSet)

    @objc(removeZuordnungen:)
    @NSManaged public func removeFromZuordnungen(_ values: NSSet)
}

// MARK: - Phase 7 Convenience

extension Arbeitsschritt {

    /// Typed status
    var schrittStatus: ArbeitsschrittStatus {
        get { ArbeitsschrittStatus(rawValue: statusRaw ?? "offen") ?? .offen }
        set { statusRaw = newValue.rawValue }
    }

    /// Anweisungs-Level
    var level: AnweisungsLevel {
        get { AnweisungsLevel(rawValue: levelRaw ?? "profi") ?? .profi }
        set { levelRaw = newValue.rawValue }
    }

    /// Alle Zuordnungen als Array
    var zuordnungenArray: [Zuordnung] {
        let set = zuordnungen as? Set<Zuordnung> ?? []
        return Array(set)
    }

    /// Aggregierter Status: Der "schlechteste" Zuordnungs-Status zaehlt
    func berechneAggregiertenStatus() -> ArbeitsschrittStatus {
        let zuordnungenListe = zuordnungenArray
        guard !zuordnungenListe.isEmpty else { return schrittStatus }

        // Blockiert hat Vorrang
        if zuordnungenListe.contains(where: { $0.zuordnungStatus == .blockiert }) {
            return .blockiert
        }

        // Wenn alle erledigt → erledigt
        if zuordnungenListe.allSatisfy({ $0.zuordnungStatus == .erledigt || $0.zuordnungStatus == .abgenommen }) {
            return .erledigt
        }

        // Wenn mindestens einer in Arbeit → in Arbeit
        if zuordnungenListe.contains(where: { $0.zuordnungStatus == .inArbeit }) {
            return .inArbeit
        }

        // Wenn mindestens einer angenommen → angenommen
        if zuordnungenListe.contains(where: { $0.zuordnungStatus == .angenommen }) {
            return .angenommen
        }

        return .offen
    }

    /// Sync Arbeitsschritt-Daten in TheBrain
    func syncToTheBrain() {
        guard let uid = id?.uuidString else { return }
        let brain = TheBrain.shared

        brain.set("^SCHRITT.\(uid).bezeichnung", bezeichnung ?? "")
        brain.set("^SCHRITT.\(uid).status", statusRaw ?? "offen")
        brain.set("^SCHRITT.\(uid).zeitvorgabe", Int(zeitvorgabe))
        brain.set("^SCHRITT.\(uid).level", levelRaw ?? "profi")

        if let einsatzId = einsatz?.id?.uuidString {
            brain.set("^SCHRITT.\(uid).einsatz", einsatzId)
        }
        if let anw = anweisung {
            brain.set("^SCHRITT.\(uid).anweisung", anw)
        }
    }
}

extension Arbeitsschritt: Identifiable {}
