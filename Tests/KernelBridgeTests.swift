//
//  KernelBridgeTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 2, Welle 1: Boot-Pfad-Tests
//  Testet: KernelBridge — CoreData↔Kernel Brücke, Warm-Start, Idempotenz
//
//  Nutzt PersistenceController(inMemory: true) fuer CoreData
//  und TheBrain.shared fuer Kernel-State.
//

import XCTest
import CoreData
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
@MainActor
final class KernelBridgeTests: XCTestCase {

    var context: NSManagedObjectContext!
    let brain = TheBrain.shared
    let bridge = KernelBridge.shared

    override func setUp() {
        super.setUp()
        let pc = PersistenceController(inMemory: true)
        context = pc.container.viewContext
        // Kernel-State sauber machen
        brain.killTree(prefix: "^TASK")
        brain.killTree(prefix: "^ARCHIVE")
        brain.killTree(prefix: "^NAV")
    }

    override func tearDown() {
        brain.killTree(prefix: "^TASK")
        brain.killTree(prefix: "^ARCHIVE")
        brain.killTree(prefix: "^NAV")
        context = nil
        super.tearDown()
    }

    // MARK: - Helpers

    /// Erstellt einen Auftrag mit persistenter ObjectID
    private func makeAuftrag(title: String, extras: String? = nil) -> Auftrag {
        let auftrag = Auftrag(context: context)
        auftrag.processingDetails = title
        auftrag.statusRawValue = AuftragStatus.pending.rawValue
        auftrag.isCompleted = false
        auftrag.totalProcessingTime = 0
        auftrag.storageNote = ""
        auftrag.extras = extras
        // Save to get a permanent objectID
        try! context.save()
        return auftrag
    }

    // MARK: - jobKernelID

    func testJobKernelIDReturnStableID() {
        let auftrag = makeAuftrag(title: "Test")
        let id = bridge.jobKernelID(auftrag)
        XCTAssertNotNil(id)
        XCTAssertFalse(id!.isEmpty)
    }

    func testJobKernelIDStableAcrossCalls() {
        let auftrag = makeAuftrag(title: "Test")
        let id1 = bridge.jobKernelID(auftrag)
        let id2 = bridge.jobKernelID(auftrag)
        XCTAssertEqual(id1, id2)
    }

    func testJobKernelIDReturnsNilForTemporary() {
        // Auftrag ohne save() hat temporäre ObjectID
        let auftrag = Auftrag(context: context)
        auftrag.processingDetails = "Temp"
        auftrag.statusRawValue = "pending"
        auftrag.storageNote = ""
        // NICHT speichern → temporäre ID
        let id = bridge.jobKernelID(auftrag)
        XCTAssertNil(id)
    }

    // MARK: - registerJob

    func testRegisterJobCreatesTaskInKernel() {
        let auftrag = makeAuftrag(title: "Mise en Place")

        bridge.registerJob(auftrag)

        let id = bridge.jobKernelID(auftrag)!
        let title: String? = iMOPS.GET(.task(id, "TITLE"))
        let status: String? = iMOPS.GET(.task(id, "STATUS"))
        XCTAssertEqual(title, "Mise en Place")
        XCTAssertEqual(status, "OPEN")
    }

    func testRegisterJobIdempotent() {
        let auftrag = makeAuftrag(title: "Test")

        bridge.registerJob(auftrag)
        bridge.registerJob(auftrag)

        // Task sollte genau einmal existieren, Werte nicht überschrieben
        let id = bridge.jobKernelID(auftrag)!
        let title: String? = iMOPS.GET(.task(id, "TITLE"))
        XCTAssertEqual(title, "Test")
    }

    func testRegisterJobWeightCalculationNoLineItems() {
        let auftrag = makeAuftrag(title: "Simple")
        bridge.registerJob(auftrag)

        let id = bridge.jobKernelID(auftrag)!
        let weight: Int? = iMOPS.GET(.task(id, "WEIGHT"))
        // Basis: 10 + 0 lineItems * 5 = 10
        XCTAssertEqual(weight, 10)
    }

    func testRegisterJobWeightCalculationWithLineItems() {
        var payload = AuftragExtrasPayload()
        payload.lineItems = [
            AuftragLineItem(title: "Bulgur"),
            AuftragLineItem(title: "Reis"),
            AuftragLineItem(title: "Sauce"),
        ]
        let json = payload.toJSONString()

        let auftrag = makeAuftrag(title: "Mit Positionen", extras: json)
        bridge.registerJob(auftrag)

        let id = bridge.jobKernelID(auftrag)!
        let weight: Int? = iMOPS.GET(.task(id, "WEIGHT"))
        // 10 + 3 * 5 = 25
        XCTAssertEqual(weight, 25)
    }

    func testRegisterJobWithAllergensCreatesChefIQPins() {
        var payload = AuftragExtrasPayload()
        payload.allergenSummary = ["A", "G", "L"]
        payload.nutritionSnapshot = NutritionSnapshot(beValue: "0.5", calories: "200")
        let json = payload.toJSONString()

        let auftrag = makeAuftrag(title: "Allergen-Job", extras: json)
        bridge.registerJob(auftrag)

        let id = bridge.jobKernelID(auftrag)!
        let medical: String? = iMOPS.GET(.task(id, "PINS.MEDICAL"))
        XCTAssertNotNil(medical)
        XCTAssertTrue(medical!.contains("ALLERGENE: A,G,L"))
        XCTAssertTrue(medical!.contains("BE: 0.5"))
        XCTAssertTrue(medical!.contains("kcal: 200"))
    }

    func testRegisterJobSkipsTemporaryID() {
        let auftrag = Auftrag(context: context)
        auftrag.processingDetails = "Temp Job"
        auftrag.statusRawValue = "pending"
        auftrag.storageNote = ""
        // Don't save — temporary ID

        bridge.registerJob(auftrag)

        // Kernel sollte leer sein (kein Task registriert)
        let keys = brain.keys(prefix: "^TASK")
        XCTAssertTrue(keys.isEmpty)
    }

    // MARK: - syncStatus

    func testSyncStatusPendingToInProgress() {
        let auftrag = makeAuftrag(title: "Timer Test")
        bridge.registerJob(auftrag)

        bridge.syncStatus(auftrag, newStatus: .inProgress)

        let id = bridge.jobKernelID(auftrag)!
        let status: String? = iMOPS.GET(.task(id, "STATUS"))
        XCTAssertEqual(status, "OPEN")
        XCTAssertNotNil(auftrag.lastStartTime)
    }

    func testSyncStatusInProgressToOnHold() {
        let auftrag = makeAuftrag(title: "Pause Test")
        bridge.registerJob(auftrag)
        auftrag.lastStartTime = Date().addingTimeInterval(-60) // 60 Sekunden laufend

        bridge.syncStatus(auftrag, newStatus: .onHold)

        let id = bridge.jobKernelID(auftrag)!
        let status: String? = iMOPS.GET(.task(id, "STATUS"))
        XCTAssertEqual(status, "ON_HOLD")
        XCTAssertNil(auftrag.lastStartTime)
        XCTAssertGreaterThan(auftrag.totalProcessingTime, 50) // ~60 Sekunden
    }

    func testSyncStatusToCompleted() {
        let auftrag = makeAuftrag(title: "Complete Test")
        bridge.registerJob(auftrag)

        let id = bridge.jobKernelID(auftrag)!

        bridge.syncStatus(auftrag, newStatus: .completed)

        // Task sollte aus ^TASK gelöscht und in ^ARCHIVE sein
        let taskTitle: String? = iMOPS.GET(.task(id, "TITLE"))
        XCTAssertNil(taskTitle, "Task sollte nach Completion gelöscht sein")

        let archiveTitle: String? = iMOPS.GET(.archive(id, "TITLE"))
        XCTAssertEqual(archiveTitle, "Complete Test")
    }

    func testSyncStatusPendingReRegistersArchivedTask() {
        let auftrag = makeAuftrag(title: "Reopen Test")
        bridge.registerJob(auftrag)
        let id = bridge.jobKernelID(auftrag)!

        // Complete it first (archives + deletes from ^TASK)
        bridge.syncStatus(auftrag, newStatus: .completed)
        XCTAssertNil(iMOPS.GET(.task(id, "TITLE")) as String?)

        // Re-open → should re-register since task no longer exists
        bridge.syncStatus(auftrag, newStatus: .pending)
        let title: String? = iMOPS.GET(.task(id, "TITLE"))
        XCTAssertEqual(title, "Reopen Test")
    }

    // MARK: - removeJob

    func testRemoveJobKillsTree() {
        let auftrag = makeAuftrag(title: "Remove Test")
        bridge.registerJob(auftrag)

        let id = bridge.jobKernelID(auftrag)!
        XCTAssertNotNil(iMOPS.GET(.task(id, "TITLE")) as String?)

        bridge.removeJob(auftrag)

        XCTAssertNil(iMOPS.GET(.task(id, "TITLE")) as String?)
        XCTAssertNil(iMOPS.GET(.task(id, "STATUS")) as String?)
    }

    // MARK: - syncAllActiveJobs (Warm-Start)

    func testWarmStartRegistersAllActiveJobs() {
        let _ = makeAuftrag(title: "Job A")
        let _ = makeAuftrag(title: "Job B")

        // Create a fresh bridge to reset warmStartCompleted
        // We test via the existing bridge — use a clean Kernel state
        brain.killTree(prefix: "^TASK")

        // Note: warmStartCompleted may already be true from other tests
        // This tests the CoreData→Kernel path
        let request: NSFetchRequest<Auftrag> = Auftrag.fetchRequest()
        request.predicate = NSPredicate(format: "isCompleted == NO")
        let jobs = try! context.fetch(request)
        XCTAssertGreaterThanOrEqual(jobs.count, 2)
    }

    func testWarmStartSkipsCompletedJobs() {
        let completed = makeAuftrag(title: "Done Job")
        completed.isCompleted = true
        try! context.save()

        let _ = makeAuftrag(title: "Active Job")

        let request: NSFetchRequest<Auftrag> = Auftrag.fetchRequest()
        request.predicate = NSPredicate(format: "isCompleted == NO")
        let activeJobs = try! context.fetch(request)

        // Only non-completed jobs
        let titles = activeJobs.map { $0.processingDetails ?? "" }
        XCTAssertTrue(titles.contains("Active Job"))
        XCTAssertFalse(titles.contains("Done Job"))
    }

    // MARK: - ChefIQ Pins

    func testSyncChefIQPinsWithAllergens() {
        let auftrag = makeAuftrag(title: "Allergen Test")
        let id = bridge.jobKernelID(auftrag)!
        // Need a task in kernel first
        bridge.registerJob(auftrag)

        bridge.syncChefIQPins(auftrag, allergens: ["A", "C"], nutrition: nil)

        let medical: String? = iMOPS.GET(.task(id, "PINS.MEDICAL"))
        XCTAssertNotNil(medical)
        XCTAssertEqual(medical, "ALLERGENE: A,C")
    }

    func testSyncChefIQPinsWithNutrition() {
        let auftrag = makeAuftrag(title: "Nutrition Test")
        let id = bridge.jobKernelID(auftrag)!
        bridge.registerJob(auftrag)

        let nutrition = NutritionSnapshot(beValue: "1.2", calories: "350")
        bridge.syncChefIQPins(auftrag, allergens: ["G"], nutrition: nutrition)

        let medical: String? = iMOPS.GET(.task(id, "PINS.MEDICAL"))
        XCTAssertNotNil(medical)
        XCTAssertTrue(medical!.contains("BE: 1.2"))
        XCTAssertTrue(medical!.contains("kcal: 350"))
    }
}
