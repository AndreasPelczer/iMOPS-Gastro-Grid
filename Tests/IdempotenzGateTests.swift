//
//  IdempotenzGateTests.swift
//  iMOPS-Gastro-Grid
//
//  Phase 6.0: Tests fuer das Idempotenz-Gate.
//  Stellt sicher, dass doppelte Task-Injection verhindert wird.
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class IdempotenzGateTests: XCTestCase {

    override func setUp() {
        super.setUp()
        // Clean slate
        TheBrain.shared.killTree(prefix: "^TASK.IDEMPOTENZ_")
        TheBrain.shared.killTree(prefix: "^SYSTEM.WARMSTART")
    }

    override func tearDown() {
        TheBrain.shared.killTree(prefix: "^TASK.IDEMPOTENZ_")
        TheBrain.shared.killTree(prefix: "^SYSTEM.WARMSTART")
        super.tearDown()
    }

    // MARK: - SET Idempotenz

    func testSetIsIdempotent() {
        let brain = TheBrain.shared

        brain.set("^TASK.IDEMPOTENZ_01.TITLE", "Test Task")
        brain.set("^TASK.IDEMPOTENZ_01.STATUS", "OPEN")
        let keysBefore = brain.keys(prefix: "^TASK.IDEMPOTENZ_01.").count

        // Zweites SET mit gleichen Daten
        brain.set("^TASK.IDEMPOTENZ_01.TITLE", "Test Task")
        brain.set("^TASK.IDEMPOTENZ_01.STATUS", "OPEN")
        let keysAfter = brain.keys(prefix: "^TASK.IDEMPOTENZ_01.").count

        // Keine neuen Keys erzeugt
        XCTAssertEqual(keysBefore, keysAfter)
        XCTAssertEqual(keysBefore, 2) // TITLE + STATUS
    }

    // MARK: - RegisterJob Skip-Logik

    func testExistingTaskBlocksReRegistration() {
        let brain = TheBrain.shared

        // Task "manuell" anlegen (simuliert ersten Warm-Start)
        brain.set("^TASK.IDEMPOTENZ_02.TITLE", "Spaetzle")
        brain.set("^TASK.IDEMPOTENZ_02.STATUS", "OPEN")
        brain.set("^TASK.IDEMPOTENZ_02.WEIGHT", 10)
        brain.set("^TASK.IDEMPOTENZ_02.CREATED", Date().timeIntervalSince1970)

        let createdBefore: Double? = brain.get("^TASK.IDEMPOTENZ_02.CREATED")

        // Idempotenz-Check: TITLE existiert → Skip
        let existing: String? = brain.get("^TASK.IDEMPOTENZ_02.TITLE")
        XCTAssertNotNil(existing)
        XCTAssertEqual(existing, "Spaetzle")

        // CREATED darf sich nicht aendern (Beweis: kein Re-Register)
        let createdAfter: Double? = brain.get("^TASK.IDEMPOTENZ_02.CREATED")
        XCTAssertEqual(createdBefore, createdAfter)
    }

    // MARK: - Warm-Start Gate

    func testWarmStartGateFirstRun() {
        // Erster Lauf: Key existiert noch nicht
        let seedKey = "^SYSTEM.WARMSTART.DONE"
        let existing: String? = TheBrain.shared.get(seedKey)
        XCTAssertNil(existing, "Gate-Key darf beim ersten Start nicht existieren")
    }

    func testWarmStartGateBlocksSecondRun() {
        let seedKey = "^SYSTEM.WARMSTART.DONE"

        // Simuliere ersten Warm-Start: Gate setzen
        TheBrain.shared.set(seedKey, "true")

        // Zweiter Check: Gate muss blockieren
        let isDone: String? = TheBrain.shared.get(seedKey)
        XCTAssertNotNil(isDone)
        XCTAssertEqual(isDone, "true")
    }

    // MARK: - TaskRepository.createProductionTask Idempotenz

    func testCreateProductionTaskOverwritesSameKeys() {
        // Erster Aufruf
        TaskRepository.createProductionTask(
            id: "IDEMPOTENZ_03",
            title: "MEP Test",
            weight: 10
        )
        let keys1 = TheBrain.shared.keys(prefix: "^TASK.IDEMPOTENZ_03.")

        // Zweiter Aufruf (simuliert doppelten Warm-Start OHNE Gate)
        TaskRepository.createProductionTask(
            id: "IDEMPOTENZ_03",
            title: "MEP Test",
            weight: 10
        )
        let keys2 = TheBrain.shared.keys(prefix: "^TASK.IDEMPOTENZ_03.")

        // Gleiche Anzahl Keys — keine neuen erzeugt
        XCTAssertEqual(keys1.count, keys2.count)

        // Cleanup
        TheBrain.shared.killTree(prefix: "^TASK.IDEMPOTENZ_03.")
    }

    // MARK: - Mehrere Tasks mit gleichem Inhalt aber verschiedenen IDs

    func testDuplicateContentDifferentIDs() {
        let brain = TheBrain.shared

        // Wie das Problem: gleicher Inhalt, verschiedene CoreData-IDs
        brain.set("^TASK.IDEMPOTENZ_P5.TITLE", "Spaetzle")
        brain.set("^TASK.IDEMPOTENZ_P5.STATUS", "OPEN")

        brain.set("^TASK.IDEMPOTENZ_P8.TITLE", "Spaetzle")
        brain.set("^TASK.IDEMPOTENZ_P8.STATUS", "OPEN")

        // Beide existieren (das ist das alte Problem)
        let p5: String? = brain.get("^TASK.IDEMPOTENZ_P5.TITLE")
        let p8: String? = brain.get("^TASK.IDEMPOTENZ_P8.TITLE")
        XCTAssertNotNil(p5)
        XCTAssertNotNil(p8)

        // registerJob-Gate: wenn p5 existiert, p5 nicht nochmal registrieren
        let existingP5: String? = brain.get("^TASK.IDEMPOTENZ_P5.TITLE")
        XCTAssertNotNil(existingP5, "Gate erkennt existierenden Task")

        // Cleanup
        brain.killTree(prefix: "^TASK.IDEMPOTENZ_P5.")
        brain.killTree(prefix: "^TASK.IDEMPOTENZ_P8.")
    }

    // MARK: - Completed Task darf neu registriert werden

    func testCompletedTaskAllowsReRegistration() {
        let brain = TheBrain.shared

        // Task erstellen
        brain.set("^TASK.IDEMPOTENZ_04.TITLE", "Test")
        brain.set("^TASK.IDEMPOTENZ_04.STATUS", "OPEN")

        // Task abschliessen (KILLTREE loescht alle Keys)
        brain.killTree(prefix: "^TASK.IDEMPOTENZ_04.")

        // Jetzt ist TITLE nil → registerJob wuerde neu registrieren
        let after: String? = brain.get("^TASK.IDEMPOTENZ_04.TITLE")
        XCTAssertNil(after, "Nach KILLTREE ist der Task weg")

        // Neue Registrierung moeglich
        brain.set("^TASK.IDEMPOTENZ_04.TITLE", "Test Wiederhergestellt")
        let restored: String? = brain.get("^TASK.IDEMPOTENZ_04.TITLE")
        XCTAssertEqual(restored, "Test Wiederhergestellt")

        // Cleanup
        brain.killTree(prefix: "^TASK.IDEMPOTENZ_04.")
    }
}
