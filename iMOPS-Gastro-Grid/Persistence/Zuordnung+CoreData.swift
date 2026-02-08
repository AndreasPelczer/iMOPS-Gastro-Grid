//
//  Zuordnung+CoreData.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7: Zuordnung = Zuweisung eines Mitarbeiters zu einem Arbeitsschritt.
//  Composite-Identitaet: Schritt + Employee
//
//  Status-Flow:
//  offen → angenommen (auto) → in_arbeit → erledigt / blockiert
//

import Foundation
import CoreData

@objc(Zuordnung)
public class Zuordnung: NSManagedObject {}

extension Zuordnung {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Zuordnung> {
        return NSFetchRequest<Zuordnung>(entityName: "Zuordnung")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var statusRaw: String?
    @NSManaged public var startZeit: Date?
    @NSManaged public var endeZeit: Date?
    @NSManaged public var angenommenZeit: Date?
    @NSManaged public var notiz: String?
    @NSManaged public var nachweisFoto: String?       // Pfad zum Foto
    @NSManaged public var blockiertGrundRaw: String?
    @NSManaged public var blockiertFreitext: String?

    // Relationships
    @NSManaged public var schritt: Arbeitsschritt?
    @NSManaged public var employee: Employee?
}

// MARK: - Phase 7 Convenience

extension Zuordnung {

    /// Typed status
    var zuordnungStatus: ArbeitsschrittStatus {
        get { ArbeitsschrittStatus(rawValue: statusRaw ?? "offen") ?? .offen }
        set { statusRaw = newValue.rawValue }
    }

    /// Typed blockiert-Grund
    var blockiertGrund: BlockiertGrund? {
        get {
            guard let raw = blockiertGrundRaw else { return nil }
            return BlockiertGrund(rawValue: raw)
        }
        set { blockiertGrundRaw = newValue?.rawValue }
    }

    // MARK: - Status-Uebergaenge

    /// Auto-Annahme: Wird automatisch gesetzt wenn MA den Schritt oeffnet
    /// oder Status auf "In Arbeit" wechselt.
    /// "Keine Extra-Aktion fuer Profis, sauberer Zeitstempel fuer Audit."
    func autoAnnahme(userId: String) {
        guard angenommenZeit == nil else { return }
        angenommenZeit = Date()

        if zuordnungStatus == .offen {
            zuordnungStatus = .angenommen
        }

        syncToTheBrain()

        TheBrain.shared.auditTrail?.log(
            action: "SCHRITT_ANGENOMMEN",
            userId: userId,
            details: "Schritt: \(schritt?.bezeichnung ?? "?"), Auto-Annahme",
            actorType: "user",
            result: "OK"
        )
    }

    /// Startet die Arbeit am Schritt
    func starten(userId: String) -> Bool {
        guard zuordnungStatus.kannWechselnZu(.inArbeit) else { return false }

        // Auto-Annahme falls noch nicht geschehen
        autoAnnahme(userId: userId)

        zuordnungStatus = .inArbeit
        startZeit = startZeit ?? Date() // Nur beim ersten Mal setzen

        syncToTheBrain()

        TheBrain.shared.auditTrail?.log(
            action: "SCHRITT_GESTARTET",
            userId: userId,
            details: "Schritt: \(schritt?.bezeichnung ?? "?")",
            actorType: "user",
            result: "OK"
        )
        return true
    }

    /// Markiert den Schritt als erledigt
    func fertigMelden(userId: String) -> Bool {
        guard zuordnungStatus.kannWechselnZu(.erledigt) else { return false }

        zuordnungStatus = .erledigt
        endeZeit = Date()

        syncToTheBrain()

        TheBrain.shared.auditTrail?.log(
            action: "SCHRITT_ERLEDIGT",
            userId: userId,
            details: "Schritt: \(schritt?.bezeichnung ?? "?"), Dauer: \(dauerMinuten ?? 0) Min",
            actorType: "user",
            result: "OK"
        )
        return true
    }

    /// Blockiert den Schritt mit Pflicht-Grund
    func blockieren(userId: String, grund: BlockiertGrund, freitext: String? = nil) -> Bool {
        guard zuordnungStatus.kannWechselnZu(.blockiert) else { return false }

        zuordnungStatus = .blockiert
        blockiertGrund = grund
        if grund.brauchtFreitext {
            blockiertFreitext = freitext
        }

        syncToTheBrain()

        TheBrain.shared.auditTrail?.log(
            action: "SCHRITT_BLOCKIERT",
            userId: userId,
            details: "Schritt: \(schritt?.bezeichnung ?? "?"), Grund: \(grund.displayName)\(freitext.map { " - \($0)" } ?? "")",
            actorType: "user",
            result: "BLOCKED"
        )
        return true
    }

    /// Blocker aufloesen und zurueck zu In Arbeit
    func blockerLoesen(userId: String) -> Bool {
        guard zuordnungStatus.kannWechselnZu(.inArbeit), zuordnungStatus == .blockiert else { return false }

        zuordnungStatus = .inArbeit
        blockiertGrundRaw = nil
        blockiertFreitext = nil

        syncToTheBrain()

        TheBrain.shared.auditTrail?.log(
            action: "BLOCKER_GELOEST",
            userId: userId,
            details: "Schritt: \(schritt?.bezeichnung ?? "?")",
            actorType: "user",
            result: "OK"
        )
        return true
    }

    // MARK: - Computed

    /// Dauer in Minuten (nur wenn Start und Ende vorhanden)
    var dauerMinuten: Int? {
        guard let s = startZeit, let e = endeZeit else { return nil }
        return Int(e.timeIntervalSince(s) / 60)
    }

    // MARK: - TheBrain Sync

    /// Sync Zuordnungs-Daten in TheBrain
    func syncToTheBrain() {
        guard let schrittId = schritt?.id?.uuidString,
              let empId = employee?.id?.uuidString else { return }

        let brain = TheBrain.shared
        let prefix = "^ZUORDNUNG.\(schrittId).\(empId)"

        brain.set("\(prefix).status", statusRaw ?? "offen")

        if let az = angenommenZeit {
            brain.set("\(prefix).angenommen", az.timeIntervalSince1970)
        }
        if let sz = startZeit {
            brain.set("\(prefix).start", sz.timeIntervalSince1970)
        }
        if let ez = endeZeit {
            brain.set("\(prefix).ende", ez.timeIntervalSince1970)
        }
        if let bg = blockiertGrundRaw {
            brain.set("\(prefix).blockiertGrund", bg)
        }
    }
}

extension Zuordnung: Identifiable {}
