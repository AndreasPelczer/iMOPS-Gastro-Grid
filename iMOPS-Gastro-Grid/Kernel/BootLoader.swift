//
//  BootLoader.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase A: Boot-Zeit Sync CoreData → TheBrain.
//
//  Wird beim App-Start aufgerufen, NACH rebuildFromJournal.
//  Lädt alle Employees + Events aus CoreData in den Brain,
//  damit Kernel-native Views sofort Daten haben.
//
//  Langfristig (Phase C): Dieser Code wird entfernt, wenn
//  CoreData komplett eliminiert ist und alle Daten im Journal liegen.
//

import Foundation
import CoreData

@available(iOS 17.0, *)
enum BootLoader {

    /// Alle aktiven + inaktiven Employees aus CoreData in den Brain laden.
    /// Schreibt ^USER.{UUID}.name, .rolle, .aktiv
    static func syncEmployees(context: NSManagedObjectContext) {
        let req: NSFetchRequest<Employee> = Employee.fetchRequest()
        guard let employees = try? context.fetch(req) else {
            print("iMOPS-BOOT: Employee-Sync fehlgeschlagen (Fetch error)")
            return
        }

        for emp in employees {
            emp.syncToTheBrain()
        }

        print("iMOPS-BOOT: \(employees.count) Employees in Brain geladen.")
    }

    /// Alle Events/Aufträge aus CoreData in den Brain laden.
    /// Schreibt ^AUFTRAG.{ID}.titel, .kunde, .prioritaet, .deadline, .nummer
    static func syncEvents(context: NSManagedObjectContext) {
        let req: NSFetchRequest<Event> = Event.fetchRequest()
        guard let events = try? context.fetch(req) else {
            print("iMOPS-BOOT: Event-Sync fehlgeschlagen (Fetch error)")
            return
        }

        for event in events {
            event.syncAuftragToTheBrain()
        }

        print("iMOPS-BOOT: \(events.count) Events/Aufträge in Brain geladen.")
    }

    /// Vollständiger Boot-Sync: Employees + Events.
    /// Aufrufen nach rebuildFromJournal(), vor UI-Start.
    static func warmUp(context: NSManagedObjectContext) {
        syncEmployees(context: context)
        syncEvents(context: context)
    }
}
