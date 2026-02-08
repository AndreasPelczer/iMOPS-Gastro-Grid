//
//  AuditTrailTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Phase 5: AuditTrail & Integrity Tests (5.3)
//  Testet: Log-Erstellung, Hash-Kette, Integritätsprüfung, Fetch
//
//  Nutzt in-memory ModelContainer für isolierte Tests.
//

import XCTest
import SwiftData
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class AuditTrailTests: XCTestCase {

    var modelContainer: ModelContainer!
    var auditTrail: AuditTrail!

    override func setUp() {
        super.setUp()
        // In-Memory ModelContainer für isolierte Tests
        let schema = Schema([AuditLogEntry.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        modelContainer = try! ModelContainer(for: schema, configurations: [config])
        auditTrail = AuditTrail(modelContainer: modelContainer)
    }

    override func tearDown() {
        auditTrail = nil
        modelContainer = nil
        super.tearDown()
    }

    // MARK: - Log

    func testLogCreatesEntry() {
        auditTrail.log(action: "TEST_ACTION", userId: "TESTER", result: "OK")

        // AuditTrail dispatcht async → kurz warten
        let expectation = XCTestExpectation(description: "Audit entry created")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entries = self.auditTrail.fetchAllEntries()
            XCTAssertEqual(entries.count, 1)
            XCTAssertEqual(entries.first?.action, "TEST_ACTION")
            XCTAssertEqual(entries.first?.userId, "TESTER")
            XCTAssertEqual(entries.first?.result, "OK")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testLogWithKey() {
        auditTrail.log(action: "SET", key: "^TASK.001.TITLE", userId: "Harry", result: "OK")

        let expectation = XCTestExpectation(description: "Entry with key")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entries = self.auditTrail.fetchAllEntries()
            XCTAssertEqual(entries.first?.key, "^TASK.001.TITLE")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testLogWithRuleViolation() {
        auditTrail.log(
            action: "SAVE_DENIED",
            key: "^TEMPERATUR.2026-02-08.K1",
            userId: "Harry",
            details: "Temperatur über Grenzwert",
            result: "DENIED",
            reason: "9.5°C über 7.0°C Grenzwert",
            ruleId: "HACCP-CCP-02"
        )

        let expectation = XCTestExpectation(description: "Rule violation entry")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertNotNil(entry)
            XCTAssertEqual(entry?.result, "DENIED")
            XCTAssertEqual(entry?.ruleId, "HACCP-CCP-02")
            XCTAssertNotNil(entry?.reason)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testLogWithSOPReference() {
        auditTrail.log(
            action: "SET",
            userId: "SYSTEM",
            actorType: "system",
            result: "OK",
            sopId: "SOP-03",
            sopVersion: "1.4"
        )

        let expectation = XCTestExpectation(description: "SOP reference entry")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertEqual(entry?.sopId, "SOP-03")
            XCTAssertEqual(entry?.sopVersion, "1.4")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testLogWithFullAuditFields() {
        auditTrail.log(
            action: "LIEFERANT_BEWERTET",
            key: "^LIEFERANT.001.BEWERTUNG",
            userId: "Andreas",
            details: "Rating A (Score: 92)",
            actorType: "user",
            actorName: "Andreas Pelczer",
            objectType: "Lieferant",
            objectId: "001",
            result: "OK"
        )

        let expectation = XCTestExpectation(description: "Full audit fields")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertEqual(entry?.actorType, "user")
            XCTAssertEqual(entry?.actorName, "Andreas Pelczer")
            XCTAssertEqual(entry?.objectType, "Lieferant")
            XCTAssertEqual(entry?.objectId, "001")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    // MARK: - Hash-Kette

    func testHashChainNotEmpty() {
        auditTrail.log(action: "ACTION_1", userId: "TESTER", result: "OK")

        let expectation = XCTestExpectation(description: "Hash not empty")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertNotNil(entry?.chainHash)
            XCTAssertFalse(entry?.chainHash.isEmpty ?? true)
            // SHA-256 = 64 hex chars
            XCTAssertEqual(entry?.chainHash.count, 64)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testFirstEntryPrevHashIsGenesis() {
        auditTrail.log(action: "FIRST", userId: "TESTER", result: "OK")

        let expectation = XCTestExpectation(description: "Genesis hash")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertEqual(entry?.prevHash, "GENESIS")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testHashChainLinked() {
        auditTrail.log(action: "ACTION_1", userId: "TESTER", result: "OK")
        auditTrail.log(action: "ACTION_2", userId: "TESTER", result: "OK")

        let expectation = XCTestExpectation(description: "Chain linked")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            let entries = self.auditTrail.fetchAllEntries()
            XCTAssertEqual(entries.count, 2)
            // Zweiter Eintrag zeigt auf Hash des ersten
            XCTAssertEqual(entries[1].prevHash, entries[0].chainHash)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 3.0)
    }

    func testHashesAreUnique() {
        auditTrail.log(action: "ACTION_1", userId: "TESTER", result: "OK")
        auditTrail.log(action: "ACTION_2", userId: "TESTER", result: "OK")
        auditTrail.log(action: "ACTION_3", userId: "TESTER", result: "OK")

        let expectation = XCTestExpectation(description: "Unique hashes")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            let entries = self.auditTrail.fetchAllEntries()
            let hashes = Set(entries.map { $0.chainHash })
            XCTAssertEqual(hashes.count, entries.count, "Alle Hashes müssen einzigartig sein")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 3.0)
    }

    // MARK: - Integrity Verification

    func testIntegrityValid() {
        auditTrail.log(action: "ACTION_1", userId: "TESTER", result: "OK")
        auditTrail.log(action: "ACTION_2", userId: "TESTER", result: "OK")
        auditTrail.log(action: "ACTION_3", userId: "TESTER", result: "OK")

        let expectation = XCTestExpectation(description: "Integrity valid")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            let isValid = self.auditTrail.verifyIntegrity()
            XCTAssertTrue(isValid, "Unmanipulierte Kette muss valide sein")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 3.0)
    }

    func testIntegrityDetailedResult() {
        auditTrail.log(action: "ACTION_1", userId: "TESTER", result: "OK")
        auditTrail.log(action: "ACTION_2", userId: "TESTER", result: "OK")

        let expectation = XCTestExpectation(description: "Detailed integrity")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            let result = self.auditTrail.verifyIntegrityDetailed()
            XCTAssertTrue(result.isValid)
            XCTAssertNil(result.failedEventId)
            XCTAssertNil(result.failedAtIndex)
            XCTAssertEqual(result.checkedCount, 2)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 3.0)
    }

    func testIntegrityEmptyChain() {
        // Leere Kette = valide (nichts zu prüfen)
        let isValid = auditTrail.verifyIntegrity()
        XCTAssertTrue(isValid)
    }

    // MARK: - Fetch

    func testFetchAllOrdered() {
        auditTrail.log(action: "FIRST", userId: "TESTER", result: "OK")
        auditTrail.log(action: "SECOND", userId: "TESTER", result: "OK")
        auditTrail.log(action: "THIRD", userId: "TESTER", result: "OK")

        let expectation = XCTestExpectation(description: "Fetch ordered")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            let entries = self.auditTrail.fetchAllEntries()
            XCTAssertEqual(entries.count, 3)
            XCTAssertEqual(entries[0].action, "FIRST")
            XCTAssertEqual(entries[1].action, "SECOND")
            XCTAssertEqual(entries[2].action, "THIRD")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 3.0)
    }

    func testEntryCount() {
        auditTrail.log(action: "A", userId: "T", result: "OK")
        auditTrail.log(action: "B", userId: "T", result: "OK")

        let expectation = XCTestExpectation(description: "Entry count")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(self.auditTrail.entryCount, 2)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testFirstEntryDate() {
        let beforeLog = Date()
        auditTrail.log(action: "FIRST", userId: "T", result: "OK")

        let expectation = XCTestExpectation(description: "First entry date")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let firstDate = self.auditTrail.firstEntryDate
            XCTAssertNotNil(firstDate)
            if let d = firstDate {
                XCTAssertTrue(d >= beforeLog)
            }
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testFetchEntriesForToday() {
        auditTrail.log(action: "TODAY_ACTION", userId: "T", result: "OK")

        let expectation = XCTestExpectation(description: "Fetch today")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let todayEntries = self.auditTrail.fetchEntries(for: Date())
            XCTAssertGreaterThanOrEqual(todayEntries.count, 1)
            XCTAssertEqual(todayEntries.first?.action, "TODAY_ACTION")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    // MARK: - Entry Fields

    func testEntryHasUUID() {
        auditTrail.log(action: "UUID_TEST", userId: "T", result: "OK")

        let expectation = XCTestExpectation(description: "UUID present")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertNotNil(entry?.id)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testEntryHasTimestamp() {
        let before = Date()
        auditTrail.log(action: "TS_TEST", userId: "T", result: "OK")

        let expectation = XCTestExpectation(description: "Timestamp present")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertNotNil(entry?.timestamp)
            if let ts = entry?.timestamp {
                XCTAssertTrue(ts >= before)
                XCTAssertTrue(ts <= Date())
            }
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testEntryHasDeviceId() {
        auditTrail.log(action: "DEVICE_TEST", userId: "T", result: "OK")

        let expectation = XCTestExpectation(description: "Device ID present")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertNotNil(entry?.deviceId)
            XCTAssertFalse(entry?.deviceId.isEmpty ?? true)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testSystemActorType() {
        auditTrail.log(action: "SYS_ACTION", userId: "SYSTEM", result: "OK")

        let expectation = XCTestExpectation(description: "System actor")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertEqual(entry?.actorType, "system")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testUserActorType() {
        auditTrail.log(action: "USER_ACTION", userId: "Harry", result: "OK")

        let expectation = XCTestExpectation(description: "User actor")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let entry = self.auditTrail.fetchAllEntries().first
            XCTAssertEqual(entry?.actorType, "user")
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }
}
