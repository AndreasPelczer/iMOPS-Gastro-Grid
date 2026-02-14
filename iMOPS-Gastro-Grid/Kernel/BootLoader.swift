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
//  Phase A: Employees + Events (Basis-Felder) + Produkte + Lexikon
//  Phase B: Alle Event-Felder + Alle Auftrag-Felder
//
//  Langfristig (Phase C): Dieser Code wird entfernt, wenn
//  CoreData komplett eliminiert ist und alle Daten im Journal liegen.
//

import Foundation
import CoreData
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Boot")

@available(iOS 17.0, *)
enum BootLoader {

    /// Alle aktiven + inaktiven Employees aus CoreData in den Brain laden.
    /// Schreibt ^USER.{UUID}.name, .rolle, .aktiv
    static func syncEmployees(context: NSManagedObjectContext) {
        let req: NSFetchRequest<Employee> = Employee.fetchRequest()
        guard let employees = try? context.fetch(req) else {
            logger.info("Employee-Sync fehlgeschlagen (Fetch error)")
            return
        }

        for emp in employees {
            emp.syncToTheBrain()
        }

        logger.info("\(employees.count) Employees in Brain geladen.")
    }

    /// Alle Events/Auftraege aus CoreData in den Brain laden.
    /// Phase B: Schreibt ALLE Event-Felder (nicht nur titel/kunde/deadline/prioritaet/nummer).
    static func syncEvents(context: NSManagedObjectContext) {
        let req: NSFetchRequest<Event> = Event.fetchRequest()
        guard let events = try? context.fetch(req) else {
            logger.info("Event-Sync fehlgeschlagen (Fetch error)")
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

        logger.info("\(events.count) Events/Auftraege in Brain geladen (Phase B: alle Felder).")
    }

    /// Phase B: Alle Auftraege (Jobs) aus CoreData in den Brain laden.
    /// Schreibt ^TASK.{id}.* fuer jeden Auftrag (aktiv UND erledigt).
    static func syncJobs(context: NSManagedObjectContext) {
        let req: NSFetchRequest<Auftrag> = Auftrag.fetchRequest()
        guard let jobs = try? context.fetch(req) else {
            logger.info("Job-Sync fehlgeschlagen (Fetch error)")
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

        logger.info("\(jobs.count) Auftraege/Jobs in Brain geladen (Phase B).")
    }

    // MARK: - Phase A: Stammdaten Sync (Produkte + Lexikon)

    /// Alle Produkte aus CoreData in den Brain laden.
    /// Schreibt ^PRODUKT.{id}.* + ^ZUTAT.{productID}.{index}.*
    static func syncProducts(context: NSManagedObjectContext) {
        let req: NSFetchRequest<CDProduct> = CDProduct.fetchRequest()
        guard let products = try? context.fetch(req) else {
            logger.info("Product-Sync fehlgeschlagen (Fetch error)")
            return
        }

        let brain = TheBrain.shared
        for product in products {
            guard let id = product.id, !id.isEmpty else { continue }

            // Bereits im Brain? Skip
            if let _: String = brain.get("^PRODUKT.\(id).name") { continue }

            brain.set("^PRODUKT.\(id).name", product.name ?? "")
            brain.set("^PRODUKT.\(id).beschreibung", product.beschreibung ?? "")
            brain.set("^PRODUKT.\(id).kategorie", product.category ?? "")
            brain.set("^PRODUKT.\(id).allergene", product.allergene ?? "")
            brain.set("^PRODUKT.\(id).zusatzstoffe", product.zusatzstoffe ?? "")
            brain.set("^PRODUKT.\(id).algorithmus", product.algorithmusText ?? "")
            brain.set("^PRODUKT.\(id).kcal", product.kcal ?? "")
            brain.set("^PRODUKT.\(id).fett", product.fett ?? "")
            brain.set("^PRODUKT.\(id).zucker", product.zucker ?? "")
            brain.set("^PRODUKT.\(id).portionen", product.portionen ?? "")
            brain.set("^PRODUKT.\(id).stockQuantity", product.stockQuantity)
            brain.set("^PRODUKT.\(id).stockUnit", product.stockUnit ?? "Stk.")
            brain.set("^PRODUKT.\(id).dataSource", product.dataSource ?? "")

            // Zutaten (1:N)
            if let ingredients = product.ingredients as? Set<CDIngredient> {
                let sorted = ingredients.sorted { ($0.name ?? "") < ($1.name ?? "") }
                for (idx, ing) in sorted.enumerated() {
                    let p = "^ZUTAT.\(id).\(idx)"
                    brain.set("\(p).name", ing.name ?? "")
                    brain.set("\(p).menge", ing.menge ?? "")
                    brain.set("\(p).einheit", ing.einheit ?? "")
                }
            }
        }

        logger.info("\(products.count) Produkte in Brain geladen (Phase A).")
    }

    /// Alle Lexikon-Eintraege aus CoreData in den Brain laden.
    /// Schreibt ^LEXIKON.{id}.name, .code, .kategorie, .beschreibung, .details
    static func syncLexikon(context: NSManagedObjectContext) {
        let req: NSFetchRequest<CDLexikonEntry> = CDLexikonEntry.fetchRequest()
        guard let entries = try? context.fetch(req) else {
            logger.info("Lexikon-Sync fehlgeschlagen (Fetch error)")
            return
        }

        let brain = TheBrain.shared
        for entry in entries {
            // ID aus Code oder ObjectID
            let id: String
            if let code = entry.code, !code.isEmpty {
                id = code
            } else {
                id = entry.objectID.uriRepresentation().lastPathComponent
            }

            // Bereits im Brain? Skip
            if let _: String = brain.get("^LEXIKON.\(id).name") { continue }

            brain.set("^LEXIKON.\(id).name", entry.name ?? "")
            brain.set("^LEXIKON.\(id).code", entry.code ?? "")
            brain.set("^LEXIKON.\(id).kategorie", entry.kategorie ?? "")
            brain.set("^LEXIKON.\(id).beschreibung", entry.beschreibung ?? "")
            brain.set("^LEXIKON.\(id).details", entry.details ?? "")
        }

        logger.info("\(entries.count) Lexikon-Eintraege in Brain geladen (Phase A).")
    }

    // MARK: - Phase A: Employee erweitert (PIN + Telefon + Notiz)

    /// Erweiterte Employee-Felder in Brain laden (fuer LoginView + CrewPlanningView).
    /// Ergaenzt syncEmployees() um pinHash, telefon, notiz.
    static func syncEmployeesExtended(context: NSManagedObjectContext) {
        let req: NSFetchRequest<Employee> = Employee.fetchRequest()
        guard let employees = try? context.fetch(req) else { return }

        let brain = TheBrain.shared
        for emp in employees {
            guard let uid = emp.id?.uuidString else { continue }
            if let ph = emp.pinHash { brain.set("^USER.\(uid).pinHash", ph) }
            if let t = emp.telefon { brain.set("^USER.\(uid).telefon", t) }
            if let n = emp.notiz { brain.set("^USER.\(uid).notiz", n) }
        }

        logger.info("Employee erweiterte Felder geladen (PIN, Telefon, Notiz).")
    }

    /// Vollstaendiger Boot-Sync: Employees + Events + Jobs + Stammdaten.
    /// Aufrufen nach rebuildFromJournal(), vor UI-Start.
    static func warmUp(context: NSManagedObjectContext) {
        syncEmployees(context: context)
        syncEmployeesExtended(context: context)
        syncEvents(context: context)
        syncJobs(context: context)
        syncProducts(context: context)
        syncLexikon(context: context)
    }
}
