//
//  Event+CoreDataProperties.swift
//  test25B
//
//  Created by Andreas Pelczer on 15.12.25.
//
//  Source: test25B (einziges Vorkommen)
//  Phase 7: Erweitert um Auftrag-Felder + Einsaetze-Relationship

import Foundation
import CoreData

@objc(Event)
public class Event: NSManagedObject {}

extension Event {

    @nonobjc public class func fetchRequest() -> NSFetchRequest<Event> {
        return NSFetchRequest<Event>(entityName: "Event")
    }

    @NSManaged public var eventEndTime: Date?
    @NSManaged public var eventNumber: String?
    @NSManaged public var eventStartTime: Date?
    @NSManaged public var extras: String?
    @NSManaged public var location: String?
    @NSManaged public var name: String?
    @NSManaged public var notes: String?
    @NSManaged public var setupTime: Date?
    @NSManaged public var startTime: Date?
    @NSManaged public var timeStamp: Date?
    @NSManaged public var title: String?
    @NSManaged public var jobs: NSSet?

    // Phase 7: Auftrag-Felder (Buero-Daten)
    @NSManaged public var auftragNummer: String?
    @NSManaged public var kunde: String?
    @NSManaged public var prioritaet: String?
    @NSManaged public var deadline: Date?

    // Phase 7: Einsaetze (operative Events)
    @NSManaged public var einsaetze: NSSet?
}

// MARK: Generated accessors for jobs
extension Event {

    @objc(addJobsObject:)
    @NSManaged public func addToJobs(_ value: Auftrag)

    @objc(removeJobsObject:)
    @NSManaged public func removeFromJobs(_ value: Auftrag)

    @objc(addJobs:)
    @NSManaged public func addToJobs(_ values: NSSet)

    @objc(removeJobs:)
    @NSManaged public func removeFromJobs(_ values: NSSet)
}

// MARK: Generated accessors for einsaetze
extension Event {

    @objc(addEinsaetzeObject:)
    @NSManaged public func addToEinsaetze(_ value: NSManagedObject)

    @objc(removeEinsaetzeObject:)
    @NSManaged public func removeFromEinsaetze(_ value: NSManagedObject)

    @objc(addEinsaetze:)
    @NSManaged public func addToEinsaetze(_ values: NSSet)

    @objc(removeEinsaetze:)
    @NSManaged public func removeFromEinsaetze(_ values: NSSet)
}

// MARK: - Phase 7 Convenience
extension Event {
    enum Prioritaet: String, CaseIterable {
        case hoch = "hoch"
        case normal = "normal"
        case niedrig = "niedrig"
    }

    var auftragPrioritaet: Prioritaet {
        get { Prioritaet(rawValue: prioritaet ?? "normal") ?? .normal }
        set { prioritaet = newValue.rawValue }
    }

    /// Sync Event als Auftrag in TheBrain
    func syncAuftragToTheBrain() {
        let id = objectID.uriRepresentation().lastPathComponent
        let brain = TheBrain.shared
        brain.set("^AUFTRAG.\(id).kunde", kunde ?? "")
        brain.set("^AUFTRAG.\(id).titel", title ?? name ?? "")
        if let dl = deadline {
            brain.set("^AUFTRAG.\(id).deadline", dl.timeIntervalSince1970)
        }
        brain.set("^AUFTRAG.\(id).prioritaet", prioritaet ?? "normal")
        if let nr = auftragNummer {
            brain.set("^AUFTRAG.\(id).nummer", nr)
        }
    }
}

extension Event: Identifiable {}
