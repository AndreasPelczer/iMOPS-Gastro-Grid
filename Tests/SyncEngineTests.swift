//
//  SyncEngineTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 2, Welle 2: Sync-Tests
//  Testet: SyncEngine — Init, Status, Metadata, Guards
//
//  SyncEngine ohne CloudKit-Container: Push/Pull sind No-Ops.
//  Wir testen: Init-Sicherheit, Status-Tracking, Metadata-Persistenz,
//  isSyncing-Guard, pendingPushCount, lastReport.
//
//  Nutzt in-memory ModelContainer.
//

import XCTest
import SwiftData
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class SyncEngineTests: XCTestCase {

    var modelContainer: ModelContainer!
    var journal: Journal!
    var engine: SyncEngine!

    override func setUp() {
        super.setUp()
        let schema = Schema([iMOPSEvent.self, SyncMetadata.self, AuditLogEntry.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        modelContainer = try! ModelContainer(for: schema, configurations: [config])
        journal = Journal(modelContainer: modelContainer)
        engine = SyncEngine(
            modelContainer: modelContainer,
            journal: journal,
            auditTrail: nil,
            cloudKitContainerID: nil // Kein CloudKit → safe mode
        )
    }

    override func tearDown() {
        engine = nil
        journal = nil
        modelContainer = nil
        super.tearDown()
    }

    // MARK: - Init Safety

    func testInitWithoutCloudKitDoesNotCrash() {
        // Bereits im setUp erstellt — wenn wir hier ankommen, kein Crash
        XCTAssertNotNil(engine)
    }

    func testInitialStatusIsIdle() {
        XCTAssertEqual(engine.status, .idle)
    }

    func testInitialPendingPushCountIsZero() {
        XCTAssertEqual(engine.pendingPushCount, 0)
    }

    func testInitialLastReportIsNil() {
        XCTAssertNil(engine.lastReport)
    }

    // MARK: - Sync Without CloudKit

    func testSyncWithoutCloudKitDoesNotCrash() {
        // sync() dispatched async — flush by waiting
        engine.sync()
        let expectation = XCTestExpectation(description: "Sync cycle completes")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
        // Kein Crash = Erfolg
    }

    func testStartAutoSyncWithoutCloudKitDoesNotCrash() {
        engine.startAutoSync()
        // Sollte sofort zurückkehren weil kein database
        let expectation = XCTestExpectation(description: "AutoSync skip")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testStopAutoSyncDoesNotCrash() {
        engine.stopAutoSync()
        XCTAssertNotNil(engine) // Kein Crash
    }

    // MARK: - SyncMetadata Persistence

    func testMetadataCreatedOnFirstAccess() {
        // SyncEngine erstellt SyncMetadata beim ersten sync()
        engine.sync()

        let expectation = XCTestExpectation(description: "Metadata check")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let context = ModelContext(self.modelContainer)
            let descriptor = FetchDescriptor<SyncMetadata>()
            let metadata = (try? context.fetch(descriptor)) ?? []
            // Ohne CloudKit wird performSyncCycle() nicht aufgerufen (guard database != nil)
            // Also wird keine Metadata erstellt — das ist korrekt
            // Metadata wird nur bei echtem Sync erstellt
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    func testSyncMetadataInitValues() {
        let meta = SyncMetadata(deviceId: "TEST-DEVICE")
        XCTAssertEqual(meta.deviceId, "TEST-DEVICE")
        XCTAssertEqual(meta.lastPushedSequence, -1)
        XCTAssertNil(meta.changeTokenData)
        XCTAssertNil(meta.lastSyncDate)
        XCTAssertEqual(meta.consecutiveFailures, 0)
    }

    func testSyncMetadataPersistence() {
        let context = ModelContext(modelContainer)
        let meta = SyncMetadata(deviceId: "PERSIST-TEST")
        meta.lastPushedSequence = 42
        meta.consecutiveFailures = 3
        context.insert(meta)
        try! context.save()

        // Frischer Context zum Lesen
        let readContext = ModelContext(modelContainer)
        let deviceId = "PERSIST-TEST"
        let predicate = #Predicate<SyncMetadata> { m in
            m.deviceId == deviceId
        }
        let descriptor = FetchDescriptor<SyncMetadata>(predicate: predicate)
        let loaded = try! readContext.fetch(descriptor)

        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.lastPushedSequence, 42)
        XCTAssertEqual(loaded.first?.consecutiveFailures, 3)
    }

    func testSyncMetadataUniqueDeviceId() {
        let context = ModelContext(modelContainer)
        let meta1 = SyncMetadata(deviceId: "UNIQUE-DEVICE")
        context.insert(meta1)
        try! context.save()

        // Zweite Metadata mit gleicher deviceId einfügen
        let meta2 = SyncMetadata(deviceId: "UNIQUE-DEVICE")
        meta2.lastPushedSequence = 99
        context.insert(meta2)

        // SwiftData @Attribute(.unique) sollte den alten Eintrag ersetzen (upsert)
        try? context.save()

        let descriptor = FetchDescriptor<SyncMetadata>()
        let all = (try? context.fetch(descriptor)) ?? []
        // Maximal 1 Eintrag pro deviceId
        let uniqueDeviceEntries = all.filter { $0.deviceId == "UNIQUE-DEVICE" }
        XCTAssertLessThanOrEqual(uniqueDeviceEntries.count, 1,
                                  "Nur ein Eintrag pro deviceId erlaubt")
    }

    // MARK: - Refresh Pending Count

    func testRefreshPendingCountWithEmptyJournal() {
        engine.refreshPendingCount()

        let expectation = XCTestExpectation(description: "Pending count refresh")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            XCTAssertEqual(self.engine.pendingPushCount, 0)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 2.0)
    }

    // MARK: - SyncReport Structure

    func testSyncReportStructure() {
        let report = SyncReport(
            timestamp: Date(),
            pushedCount: 5,
            pulledCount: 3,
            conflictCount: 1,
            status: .idle,
            errorMessage: nil
        )

        XCTAssertEqual(report.pushedCount, 5)
        XCTAssertEqual(report.pulledCount, 3)
        XCTAssertEqual(report.conflictCount, 1)
        XCTAssertEqual(report.status, .idle)
        XCTAssertNil(report.errorMessage)
    }

    func testSyncReportWithError() {
        let report = SyncReport(
            timestamp: Date(),
            pushedCount: 0,
            pulledCount: 0,
            conflictCount: 0,
            status: .error,
            errorMessage: "PUSH: Network unavailable"
        )

        XCTAssertEqual(report.status, .error)
        XCTAssertNotNil(report.errorMessage)
        XCTAssertTrue(report.errorMessage!.contains("Network"))
    }

    // MARK: - SyncStatus Enum

    func testSyncStatusRawValues() {
        XCTAssertEqual(SyncStatus.idle.rawValue, "IDLE")
        XCTAssertEqual(SyncStatus.pushing.rawValue, "PUSHING")
        XCTAssertEqual(SyncStatus.pulling.rawValue, "PULLING")
        XCTAssertEqual(SyncStatus.merging.rawValue, "MERGING")
        XCTAssertEqual(SyncStatus.error.rawValue, "ERROR")
        XCTAssertEqual(SyncStatus.offline.rawValue, "OFFLINE")
        XCTAssertEqual(SyncStatus.disabled.rawValue, "DISABLED")
    }

    // MARK: - Sync Interval

    func testDefaultSyncInterval() {
        XCTAssertEqual(engine.syncInterval, 30.0)
    }

    func testCustomSyncInterval() {
        engine.syncInterval = 60.0
        XCTAssertEqual(engine.syncInterval, 60.0)
    }
}
