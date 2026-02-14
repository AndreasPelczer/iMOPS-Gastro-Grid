//
//  KernelBridge.swift
//  iMOPS-Gastro-Grid
//
//  Source: test25B (einziges Vorkommen)
//  Status: Kopiert 1:1 – braucht SwiftData-Anpassung in Phase 5
//
//  Aktuell referenziert CoreData-Typen:
//  - Auftrag (NSManagedObject)
//  - NSManagedObjectContext
//  - NSFetchRequest
//  - AuftragExtrasPayload, AuftragStatus, NutritionSnapshot
//
//  Phase 5 TODO: CoreData → SwiftData migrieren
//  - Auftrag → @Model class
//  - NSFetchRequest → #Predicate + FetchDescriptor
//  - NSManagedObjectContext → ModelContext
//

import Foundation
import CoreData
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "KernelBridge")

@MainActor
final class KernelBridge {
    static let shared = KernelBridge()
    private init() {}

    /// Phase 6.0: Idempotenz-Gate — verhindert mehrfachen Warm-Start pro Session
    private var warmStartCompleted = false

    // MARK: - Job ↔ Kernel ID

    /// Erzeugt eine stabile Kernel-ID aus der CoreData ObjectID
    func jobKernelID(_ auftrag: Auftrag) -> String? {
        guard auftrag.objectID.isTemporaryID == false else { return nil }
        // Letztes Segment der URI ist z.B. "p12" – stabil und eindeutig
        return auftrag.objectID.uriRepresentation().lastPathComponent
    }

    // MARK: - Register (Neuer Auftrag)

    /// Registriert einen CoreData-Auftrag im Kernel als ^TASK
    func registerJob(_ auftrag: Auftrag) {
        guard let id = jobKernelID(auftrag) else {
            logger.debug("Kann temporäre ObjectID nicht registrieren")
            return
        }

        // Phase 6.0: Idempotenz — Task existiert bereits im Kernel? Dann Skip.
        let existing: String? = iMOPS.GET(.task(id, "TITLE"))
        if existing != nil {
            return
        }

        let title = auftrag.processingDetails ?? "Auftrag"

        // Gewicht berechnen: Basis 10 + 5 pro Produktionsposition
        let extras = AuftragExtrasPayload.from(auftrag.extras)
        let weight = 10 + (extras.lineItems.count * 5)

        TaskRepository.createProductionTask(
            id: id,
            title: title,
            weight: weight
        )

        // ChefIQ PINS synchronisieren (falls Allergene vorhanden)
        if !extras.allergenSummary.isEmpty {
            syncChefIQPins(auftrag, allergens: extras.allergenSummary, nutrition: extras.nutritionSnapshot)
        }

        logger.debug("Job '\(title)' registriert (id: \(id), weight: \(weight))")
    }

    // MARK: - Status Sync

    /// Synchronisiert einen Status-Wechsel mit dem Kernel
    func syncStatus(_ auftrag: Auftrag, newStatus: AuftragStatus) {
        guard let id = jobKernelID(auftrag) else { return }

        switch newStatus {
        case .pending:
            // Zurück auf OPEN → Kernel reaktivieren falls nötig
            let existing: String? = iMOPS.GET(.task(id, "STATUS"))
            if existing == nil {
                // Task wurde bereits archiviert, neu registrieren
                registerJob(auftrag)
            } else {
                iMOPS.SET(.task(id, "STATUS"), "OPEN")
            }

        case .inProgress:
            iMOPS.SET(.task(id, "STATUS"), "OPEN") // OPEN = aktiv für Meier-Score
            // Timer starten
            auftrag.lastStartTime = Date()

        case .onHold:
            iMOPS.SET(.task(id, "STATUS"), "ON_HOLD")
            // Timer stoppen, Zeit akkumulieren
            if let start = auftrag.lastStartTime {
                let elapsed = Date().timeIntervalSince(start)
                auftrag.totalProcessingTime += elapsed
                auftrag.lastStartTime = nil
            }

        case .completed:
            // Timer stoppen falls noch laufend
            if let start = auftrag.lastStartTime {
                let elapsed = Date().timeIntervalSince(start)
                auftrag.totalProcessingTime += elapsed
                auftrag.lastStartTime = nil
            }
            // Kernel-Task archivieren und löschen
            TaskRepository.completeTask(id: id)
            logger.debug("Job \(id) abgeschlossen und archiviert")
        }
    }

    // MARK: - Remove (Löschen)

    /// Entfernt einen Auftrag komplett aus dem Kernel
    func removeJob(_ auftrag: Auftrag) {
        guard let id = jobKernelID(auftrag) else { return }
        iMOPS.KILLTREE(.task(id, ""))
        logger.debug("Job \(id) aus Kernel entfernt")
    }

    // MARK: - Warm-Start (App-Launch)

    /// Lädt alle aktiven Aufträge beim App-Start in den Kernel
    func syncAllActiveJobs(from context: NSManagedObjectContext) {
        // Phase 6.0: Idempotenz-Gate — nur einmal pro App-Session
        guard !warmStartCompleted else {
            logger.debug("Warm-Start bereits durchgeführt. Übersprungen.")
            return
        }

        let request: NSFetchRequest<Auftrag> = Auftrag.fetchRequest()
        request.predicate = NSPredicate(format: "isCompleted == NO")

        do {
            let activeJobs = try context.fetch(request)

            // Phase 6.0: Content-Deduplizierung — gleicher Titel = Duplikat
            var registeredTitles = Set<String>()
            var registeredCount = 0

            for job in activeJobs {
                let title = (job.processingDetails ?? "Auftrag")
                    .trimmingCharacters(in: .whitespacesAndNewlines)

                if registeredTitles.contains(title) {
                    continue
                }

                registerJob(job)
                registeredTitles.insert(title)
                registeredCount += 1
            }

            warmStartCompleted = true
            let skipped = activeJobs.count - registeredCount
            if skipped > 0 {
                logger.debug("Warm-Start abgeschlossen. \(registeredCount) Jobs registriert (\(skipped) Duplikate übersprungen)")
            } else {
                logger.debug("Warm-Start abgeschlossen. \(registeredCount) aktive Jobs im Kernel.")
            }
        } catch {
            logger.debug("Warm-Start Fehler: \(error)")
        }
    }

    // MARK: - ChefIQ PINS Sync

    /// Synchronisiert Allergen- und Nährstoffdaten als Kernel-PINS
    func syncChefIQPins(_ auftrag: Auftrag, allergens: [String], nutrition: NutritionSnapshot?) {
        guard let id = jobKernelID(auftrag) else { return }

        var medicalString = "ALLERGENE: \(allergens.joined(separator: ","))"
        if let n = nutrition {
            medicalString += " | BE: \(n.beValue) | kcal: \(n.calories)"
        }
        iMOPS.SET(.task(id, "PINS.MEDICAL"), medicalString)

        logger.debug("ChefIQ-PINS für \(id) gesetzt: \(medicalString)")
    }
}
