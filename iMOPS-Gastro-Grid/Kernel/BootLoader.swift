//
//  BootLoader.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase A+B: Boot-Zeit Sync CoreData -> TheBrain.
//
//  Wird beim App-Start aufgerufen, NACH rebuildFromJournal.
//  Laedt alle Employees + Events + Auftraege aus CoreData in den Brain,
//  damit Kernel-native Views sofort Daten haben.
//
//  Phase A: Employees + Events (Basis-Felder)
//  Phase B: Alle Event-Felder + Alle Auftrag-Felder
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

    /// Alle Events/Auftraege aus CoreData in den Brain laden.
    /// Phase B: Schreibt ALLE Event-Felder (nicht nur titel/kunde/deadline/prioritaet/nummer).
    static func syncEvents(context: NSManagedObjectContext) {
        let req: NSFetchRequest<Event> = Event.fetchRequest()
        guard let events = try? context.fetch(req) else {
            print("iMOPS-BOOT: Event-Sync fehlgeschlagen (Fetch error)")
            return
        }

        let brain = TheBrain.shared
        for event in events {
            let id = event.objectID.uriRepresentation().lastPathComponent

            // Phase A Felder (bestehend)
            brain.set("^AUFTRAG.\(id).titel", event.title ?? event.name ?? "")
            brain.set("^AUFTRAG.\(id).kunde", event.kunde ?? "")
            brain.set("^AUFTRAG.\(id).prioritaet", event.prioritaet ?? "normal")
            if let dl = event.deadline {
                brain.set("^AUFTRAG.\(id).deadline", dl.timeIntervalSince1970)
            }
            if let nr = event.auftragNummer {
                brain.set("^AUFTRAG.\(id).nummer", nr)
            }

            // Phase B Felder (neu)
            if let n = event.name { brain.set("^AUFTRAG.\(id).name", n) }
            if let n = event.notes { brain.set("^AUFTRAG.\(id).notes", n) }
            if let l = event.location { brain.set("^AUFTRAG.\(id).location", l) }
            if let en = event.eventNumber { brain.set("^AUFTRAG.\(id).eventNumber", en) }
            if let t = event.setupTime { brain.set("^AUFTRAG.\(id).setupTime", t.timeIntervalSince1970) }
            if let t = event.eventStartTime { brain.set("^AUFTRAG.\(id).eventStartTime", t.timeIntervalSince1970) }
            if let t = event.eventEndTime { brain.set("^AUFTRAG.\(id).eventEndTime", t.timeIntervalSince1970) }
            if let t = event.timeStamp { brain.set("^AUFTRAG.\(id).timeStamp", t.timeIntervalSince1970) }
            if let e = event.extras { brain.set("^AUFTRAG.\(id).extras", e) }
        }

        print("iMOPS-BOOT: \(events.count) Events/Auftraege in Brain geladen (Phase B: alle Felder).")
    }

    /// Phase B: Alle Auftraege (Jobs) aus CoreData in den Brain laden.
    /// Schreibt ^TASK.{id}.* fuer jeden Auftrag (aktiv UND erledigt).
    static func syncJobs(context: NSManagedObjectContext) {
        let req: NSFetchRequest<Auftrag> = Auftrag.fetchRequest()
        guard let jobs = try? context.fetch(req) else {
            print("iMOPS-BOOT: Job-Sync fehlgeschlagen (Fetch error)")
            return
        }

        let brain = TheBrain.shared
        for job in jobs {
            guard !job.objectID.isTemporaryID else { continue }
            let id = job.objectID.uriRepresentation().lastPathComponent

            // Bereits im Brain? Skip (verhindert Ueberschreiben von Laufzeit-Daten)
            if let _: String = brain.get("^TASK.\(id).TITLE") { continue }

            brain.set("^TASK.\(id).TITLE", job.processingDetails ?? "Auftrag")
            brain.set("^TASK.\(id).EMPLOYEE_NAME", job.employeeName ?? "")
            brain.set("^TASK.\(id).STORAGE_LOC", job.storageLocation ?? "")
            brain.set("^TASK.\(id).STORAGE_NOTE", job.storageNote ?? "")
            brain.set("^TASK.\(id).HOT_DELIVERY", job.deliveryTemperature ? "true" : "false")
            brain.set("^TASK.\(id).IS_COMPLETED", job.isCompleted ? "true" : "false")
            brain.set("^TASK.\(id).JOB_STATUS", job.status.rawValue)
            brain.set("^TASK.\(id).TOTAL_TIME", job.totalProcessingTime)
            brain.set("^TASK.\(id).CREATED", Date().timeIntervalSince1970)

            if let ls = job.lastStartTime {
                brain.set("^TASK.\(id).LAST_START", ls.timeIntervalSince1970)
            }
            if let e = job.extras {
                brain.set("^TASK.\(id).EXTRAS", e)
            }

            // Event-Referenz
            if let event = job.event, !event.objectID.isTemporaryID {
                let eventID = event.objectID.uriRepresentation().lastPathComponent
                brain.set("^TASK.\(id).EVENT_ID", eventID)
            }

            // Meier-Score Status
            let meierStatus: String
            switch job.status {
            case .pending, .inProgress: meierStatus = "OPEN"
            case .onHold: meierStatus = "ON_HOLD"
            case .completed: meierStatus = "DONE"
            }
            brain.set("^TASK.\(id).STATUS", meierStatus)

            // Weight
            let extras = AuftragExtrasPayload.from(job.extras)
            let weight = 10 + (extras.lineItems.count * 5)
            brain.set("^TASK.\(id).WEIGHT", weight)
        }

        print("iMOPS-BOOT: \(jobs.count) Auftraege/Jobs in Brain geladen (Phase B).")
    }

    /// Vollstaendiger Boot-Sync: Employees + Events + Jobs.
    /// Aufrufen nach rebuildFromJournal(), vor UI-Start.
    static func warmUp(context: NSManagedObjectContext) {
        syncEmployees(context: context)
        syncEvents(context: context)
        syncJobs(context: context)
    }
}
