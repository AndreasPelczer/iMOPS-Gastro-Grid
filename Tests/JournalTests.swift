//
//  JournalTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 2, Welle 1: Boot-Pfad-Tests
//  Testet: Journal — Event-Persistenz, Sequenz-Counter, Health-Check
//
//  Nutzt in-memory ModelContainer fuer isolierte Tests.
//

import XCTest
import SwiftData
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class JournalTests: XCTestCase {

    var modelContainer: ModelContainer!
    var journal: Journal!

    override func setUp() {
        super.setUp()
        let schema = Schema([iMOPSEvent.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        modelContainer = try! ModelContainer(for: schema, configurations: [config])
        journal = Journal(modelContainer: modelContainer)
    }

    override func tearDown() {
        journal = nil
        modelContainer = nil
        super.tearDown()
    }

    // MARK: - Helpers

    private func waitForJournal() {
        // Journal dispatcht async auf journalQueue — flush() wartet auf Completion
        journal.flush()
    }

    // MARK: - Append

    func testAppendCreatesEvent() {
        journal.append(type: .set, path: "^TASK.001.TITLE", value: "Test", userId: "TESTER")
        waitForJournal()

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.path, "^TASK.001.TITLE")
        XCTAssertEqual(events.first?.value, "Test")
        XCTAssertEqual(events.first?.userId, "TESTER")
        XCTAssertEqual(events.first?.eventType, .set)
    }

    func testAppendMultipleEvents() {
        journal.append(type: .set, path: "^TASK.001.TITLE", value: "A")
        journal.append(type: .set, path: "^TASK.002.TITLE", value: "B")
        journal.append(type: .kill, path: "^TASK.001.TITLE")
        waitForJournal()

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 3)
    }

    func testAppendWithNilValue() {
        journal.append(type: .kill, path: "^TASK.001.TITLE", value: nil)
        waitForJournal()

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 1)
        XCTAssertNil(events.first?.value)
        XCTAssertEqual(events.first?.eventType, .kill)
    }

    func testAppendAllEventTypes() {
        journal.append(type: .set, path: "^TASK.001.TITLE", value: "Test")
        journal.append(type: .kill, path: "^TASK.001.TITLE")
        journal.append(type: .killTree, path: "^TASK.001")
        journal.append(type: .navGoto, path: "^NAV", value: "DASHBOARD")
        waitForJournal()

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 4)
        XCTAssertEqual(events[0].eventType, .set)
        XCTAssertEqual(events[1].eventType, .kill)
        XCTAssertEqual(events[2].eventType, .killTree)
        XCTAssertEqual(events[3].eventType, .navGoto)
    }

    // MARK: - AppendSync

    func testAppendSyncPersistsImmediately() {
        let success = journal.appendSync(type: .set, path: "^TASK.001.STATUS", value: "OPEN")
        XCTAssertTrue(success)

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.value, "OPEN")
    }

    // MARK: - Sequence Numbers

    func testSequenceNumberMonotonic() {
        journal.append(type: .set, path: "^TASK.001.TITLE", value: "A")
        journal.append(type: .set, path: "^TASK.002.TITLE", value: "B")
        journal.append(type: .set, path: "^TASK.003.TITLE", value: "C")
        waitForJournal()

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 3)
        XCTAssertEqual(events[0].sequenceNumber, 0)
        XCTAssertEqual(events[1].sequenceNumber, 1)
        XCTAssertEqual(events[2].sequenceNumber, 2)
    }

    func testSequenceNumberOnlyIncrementsOnSave() {
        // First event should start at 0 (fresh journal)
        journal.appendSync(type: .set, path: "^TASK.001.TITLE", value: "A")
        let events = journal.fetchAll()
        XCTAssertEqual(events.first?.sequenceNumber, 0)

        // Second event should be 1
        journal.appendSync(type: .set, path: "^TASK.002.TITLE", value: "B")
        let allEvents = journal.fetchAll()
        XCTAssertEqual(allEvents.last?.sequenceNumber, 1)
    }

    func testSequenceRestoredAfterReInit() {
        // Append events to first journal
        journal.appendSync(type: .set, path: "^TASK.001.TITLE", value: "A")
        journal.appendSync(type: .set, path: "^TASK.002.TITLE", value: "B")

        // Create new journal from same container (simulates app restart)
        let journal2 = Journal(modelContainer: modelContainer)
        journal2.appendSync(type: .set, path: "^TASK.003.TITLE", value: "C")

        let events = journal2.fetchAll()
        XCTAssertEqual(events.count, 3)
        // New journal should resume from sequence 2 (max was 1, so next = 2)
        XCTAssertEqual(events.last?.sequenceNumber, 2)
    }

    // MARK: - FetchAll

    func testFetchAllReturnsChronologicalOrder() {
        journal.append(type: .set, path: "^TASK.003.TITLE", value: "C")
        journal.append(type: .set, path: "^TASK.001.TITLE", value: "A")
        journal.append(type: .set, path: "^TASK.002.TITLE", value: "B")
        waitForJournal()

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 3)
        // Ordered by sequence number, not by path
        XCTAssertEqual(events[0].path, "^TASK.003.TITLE")
        XCTAssertEqual(events[1].path, "^TASK.001.TITLE")
        XCTAssertEqual(events[2].path, "^TASK.002.TITLE")
    }

    func testFetchAllEmptyJournal() {
        let events = journal.fetchAll()
        XCTAssertTrue(events.isEmpty)
    }

    // MARK: - Fetch by Date Range

    func testFetchByDateRange() {
        let t0 = Date(timeIntervalSince1970: 1000)
        let t1 = Date(timeIntervalSince1970: 2000)
        let t2 = Date(timeIntervalSince1970: 3000)

        // We need to use appendSync and manually control timestamps
        // Since Journal creates events with Date(), we test the fetch range logic
        journal.append(type: .set, path: "^TASK.001.TITLE", value: "A")
        journal.append(type: .set, path: "^TASK.002.TITLE", value: "B")
        waitForJournal()

        let now = Date()
        let past = now.addingTimeInterval(-3600) // 1 hour ago
        let future = now.addingTimeInterval(3600) // 1 hour from now

        // All events should be within past..future
        let events = journal.fetch(from: past, to: future)
        XCTAssertEqual(events.count, 2)

        // No events in the distant past
        let oldEvents = journal.fetch(
            from: Date(timeIntervalSince1970: 0),
            to: Date(timeIntervalSince1970: 1)
        )
        XCTAssertTrue(oldEvents.isEmpty)
    }

    // MARK: - Event Count

    func testEventCount() {
        XCTAssertEqual(journal.eventCount, 0)

        journal.append(type: .set, path: "^TASK.001.TITLE", value: "A")
        journal.append(type: .set, path: "^TASK.002.TITLE", value: "B")
        waitForJournal()

        XCTAssertEqual(journal.eventCount, 2)
    }

    // MARK: - Persistence Health Check

    func testPersistenceHealthCheckNoGaps() {
        journal.appendSync(type: .set, path: "^TASK.001.TITLE", value: "A")
        journal.appendSync(type: .set, path: "^TASK.002.TITLE", value: "B")
        journal.appendSync(type: .set, path: "^TASK.003.TITLE", value: "C")

        let (count, gaps, lastSeq) = journal.persistenceHealthCheck()
        XCTAssertEqual(count, 3)
        XCTAssertEqual(gaps, 0)
        XCTAssertEqual(lastSeq, 2)
    }

    func testPersistenceHealthCheckEmptyJournal() {
        let (count, gaps, lastSeq) = journal.persistenceHealthCheck()
        XCTAssertEqual(count, 0)
        XCTAssertEqual(gaps, 0)
        XCTAssertEqual(lastSeq, -1)
    }

    // MARK: - Flush

    func testFlushWaitsForPending() {
        // Append multiple events asynchronously
        for i in 0..<10 {
            journal.append(type: .set, path: "^TASK.\(i).TITLE", value: "Event \(i)")
        }
        // flush() should block until all 10 are persisted
        journal.flush()

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 10)
    }

    // MARK: - Failed Save Count

    func testFailedSaveCountStartsAtZero() {
        XCTAssertEqual(journal.failedSaveCount, 0)
    }

    // MARK: - Concurrent Appends

    func testConcurrentAppendsPreserveOrder() {
        // Append 50 events rapidly
        for i in 0..<50 {
            journal.append(type: .set, path: "^TASK.\(String(format: "%03d", i)).TITLE", value: "E\(i)")
        }
        waitForJournal()

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 50)

        // Sequence numbers should be monotonically increasing
        for i in 0..<events.count {
            XCTAssertEqual(events[i].sequenceNumber, i, "Sequence gap at index \(i)")
        }
    }

    // MARK: - Device ID

    func testEventsHaveDeviceId() {
        journal.appendSync(type: .set, path: "^TASK.001.TITLE", value: "Test")
        let events = journal.fetchAll()
        XCTAssertNotNil(events.first?.deviceId)
        XCTAssertFalse(events.first!.deviceId.isEmpty)
    }

    // MARK: - Event UUID

    func testEventsHaveUniqueIDs() {
        journal.appendSync(type: .set, path: "^TASK.001.TITLE", value: "A")
        journal.appendSync(type: .set, path: "^TASK.002.TITLE", value: "B")

        let events = journal.fetchAll()
        XCTAssertEqual(events.count, 2)
        XCTAssertNotEqual(events[0].id, events[1].id)
    }
}
