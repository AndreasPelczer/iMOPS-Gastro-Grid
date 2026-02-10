//
//  ConflictResolverTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 2, Welle 2: Sync-Tests
//  Testet: ConflictResolver — LWW, Protected Paths, Global Order, Conflict Detection
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class ConflictResolverTests: XCTestCase {

    // MARK: - Helpers

    private func makeEvent(
        path: String,
        value: String? = nil,
        ts: Date = Date(),
        deviceId: String = "DEVICE-A",
        seq: Int = 0
    ) -> iMOPSEvent {
        iMOPSEvent(
            ts: ts,
            type: .set,
            path: path,
            value: value,
            userId: "TEST",
            deviceId: deviceId,
            sequenceNumber: seq
        )
    }

    private let t0 = Date(timeIntervalSince1970: 1000)
    private let t1 = Date(timeIntervalSince1970: 1001)
    private let t2 = Date(timeIntervalSince1970: 1002)
    private let t5 = Date(timeIntervalSince1970: 1005)
    private let t10 = Date(timeIntervalSince1970: 1010)

    // MARK: - Last-Writer-Wins (Standard Paths)

    func testLWWNewerTimestampWins() {
        let local = makeEvent(path: "^TASK.001.STATUS", value: "OPEN", ts: t0, deviceId: "A")
        let remote = makeEvent(path: "^TASK.001.STATUS", value: "DONE", ts: t1, deviceId: "B")

        let resolution = ConflictResolver.resolve(local: local, remote: remote)

        XCTAssertEqual(resolution.winner.id, remote.id, "Neuerer Timestamp sollte gewinnen")
        XCTAssertEqual(resolution.winner.value, "DONE")
        XCTAssertTrue(resolution.reason.contains("LWW"))
    }

    func testLWWOlderTimestampLoses() {
        let local = makeEvent(path: "^TASK.001.STATUS", value: "DONE", ts: t2, deviceId: "A")
        let remote = makeEvent(path: "^TASK.001.STATUS", value: "OPEN", ts: t0, deviceId: "B")

        let resolution = ConflictResolver.resolve(local: local, remote: remote)

        XCTAssertEqual(resolution.winner.id, local.id, "Local mit neuerem Timestamp sollte gewinnen")
    }

    func testLWWSameTimestampDeviceIdTiebreaker() {
        let local = makeEvent(path: "^TASK.001.STATUS", value: "A-VALUE", ts: t0, deviceId: "DEVICE-A")
        let remote = makeEvent(path: "^TASK.001.STATUS", value: "Z-VALUE", ts: t0, deviceId: "DEVICE-Z")

        let resolution = ConflictResolver.resolve(local: local, remote: remote)

        // DeviceId lexikographisch höher gewinnt: "DEVICE-Z" > "DEVICE-A"
        XCTAssertEqual(resolution.winner.id, remote.id, "Höherer DeviceId sollte bei gleichem Timestamp gewinnen")
        XCTAssertTrue(resolution.reason.contains("TIEBREAKER"))
    }

    func testLWWTiebreakerIsDeterministic() {
        let eventA = makeEvent(path: "^TASK.001.X", value: "1", ts: t0, deviceId: "AAA")
        let eventB = makeEvent(path: "^TASK.001.X", value: "2", ts: t0, deviceId: "ZZZ")

        // Egal ob local/remote vertauscht: Ergebnis muss gleich sein
        let res1 = ConflictResolver.resolve(local: eventA, remote: eventB)
        let res2 = ConflictResolver.resolve(local: eventB, remote: eventA)

        XCTAssertEqual(res1.winner.deviceId, res2.winner.deviceId,
                       "Tiebreaker muss deterministisch sein unabhängig von local/remote Reihenfolge")
        XCTAssertEqual(res1.winner.deviceId, "ZZZ")
    }

    // MARK: - Protected Paths (First-Writer-Wins)

    func testProtectedPathArchiveFirstWriterWins() {
        let local = makeEvent(path: "^ARCHIVE.001.DONE", value: "true", ts: t0, deviceId: "A")
        let remote = makeEvent(path: "^ARCHIVE.001.DONE", value: "false", ts: t1, deviceId: "B")

        let resolution = ConflictResolver.resolve(local: local, remote: remote)

        XCTAssertEqual(resolution.winner.id, local.id, "Bei geschützten Pfaden gewinnt der Erste")
        XCTAssertEqual(resolution.winner.value, "true")
        XCTAssertTrue(resolution.reason.contains("HACCP-SCHUTZ"))
    }

    func testProtectedPathHACCPSealImmutable() {
        let local = makeEvent(path: "^HACCP.SEAL.T001", value: "SEALED", ts: t0, deviceId: "A")
        let remote = makeEvent(path: "^HACCP.SEAL.T001", value: "UNSEALED", ts: t1, deviceId: "B")

        let resolution = ConflictResolver.resolve(local: local, remote: remote)

        XCTAssertEqual(resolution.winner.id, local.id)
        XCTAssertEqual(resolution.winner.value, "SEALED")
    }

    func testProtectedPathRemoteOlderStillWins() {
        // Remote hat den älteren Timestamp → gewinnt bei Protected Paths
        let local = makeEvent(path: "^ARCHIVE.002.TITLE", value: "Späterer", ts: t2, deviceId: "A")
        let remote = makeEvent(path: "^ARCHIVE.002.TITLE", value: "Erster", ts: t0, deviceId: "B")

        let resolution = ConflictResolver.resolve(local: local, remote: remote)

        XCTAssertEqual(resolution.winner.id, remote.id, "Ältester Eintrag gewinnt bei Protected Paths")
        XCTAssertEqual(resolution.winner.value, "Erster")
    }

    func testNonProtectedPathUsesLWW() {
        // ^TASK ist NICHT geschützt
        let local = makeEvent(path: "^TASK.001.STATUS", value: "OPEN", ts: t0, deviceId: "A")
        let remote = makeEvent(path: "^TASK.001.STATUS", value: "DONE", ts: t1, deviceId: "B")

        let resolution = ConflictResolver.resolve(local: local, remote: remote)

        XCTAssertEqual(resolution.winner.id, remote.id, "^TASK nutzt LWW, nicht First-Writer")
    }

    // MARK: - Global Order

    func testGlobalOrderByTimestamp() {
        let events = [
            makeEvent(path: "^TASK.002", ts: t2, deviceId: "A", seq: 0),
            makeEvent(path: "^TASK.001", ts: t0, deviceId: "A", seq: 1),
            makeEvent(path: "^TASK.003", ts: t1, deviceId: "A", seq: 2),
        ]

        let sorted = ConflictResolver.globalOrder(events)

        XCTAssertEqual(sorted[0].path, "^TASK.001") // t0
        XCTAssertEqual(sorted[1].path, "^TASK.003") // t1
        XCTAssertEqual(sorted[2].path, "^TASK.002") // t2
    }

    func testGlobalOrderTiebreakerByDeviceId() {
        let events = [
            makeEvent(path: "^Z", ts: t0, deviceId: "DEV-Z", seq: 0),
            makeEvent(path: "^A", ts: t0, deviceId: "DEV-A", seq: 0),
            makeEvent(path: "^M", ts: t0, deviceId: "DEV-M", seq: 0),
        ]

        let sorted = ConflictResolver.globalOrder(events)

        // Gleicher Timestamp → DeviceId ASC
        XCTAssertEqual(sorted[0].deviceId, "DEV-A")
        XCTAssertEqual(sorted[1].deviceId, "DEV-M")
        XCTAssertEqual(sorted[2].deviceId, "DEV-Z")
    }

    func testGlobalOrderTiebreakerBySequenceNumber() {
        let events = [
            makeEvent(path: "^C", ts: t0, deviceId: "DEV-A", seq: 3),
            makeEvent(path: "^A", ts: t0, deviceId: "DEV-A", seq: 1),
            makeEvent(path: "^B", ts: t0, deviceId: "DEV-A", seq: 2),
        ]

        let sorted = ConflictResolver.globalOrder(events)

        // Gleicher Timestamp + DeviceId → Sequence ASC
        XCTAssertEqual(sorted[0].sequenceNumber, 1)
        XCTAssertEqual(sorted[1].sequenceNumber, 2)
        XCTAssertEqual(sorted[2].sequenceNumber, 3)
    }

    func testGlobalOrderDeterministic() {
        let events = [
            makeEvent(path: "^A", ts: t0, deviceId: "DEV-B", seq: 1),
            makeEvent(path: "^B", ts: t1, deviceId: "DEV-A", seq: 0),
            makeEvent(path: "^C", ts: t0, deviceId: "DEV-A", seq: 2),
            makeEvent(path: "^D", ts: t2, deviceId: "DEV-C", seq: 0),
        ]

        // Reihenfolge muss bei mehrfachem Aufruf identisch sein
        let sorted1 = ConflictResolver.globalOrder(events)
        let sorted2 = ConflictResolver.globalOrder(events.reversed())

        for i in 0..<sorted1.count {
            XCTAssertEqual(sorted1[i].id, sorted2[i].id,
                           "globalOrder muss deterministisch sein bei Index \(i)")
        }
    }

    func testGlobalOrderConvergenceAcrossDevices() {
        // Drei "Geräte" haben dieselben Events in unterschiedlicher Reihenfolge
        let e1 = makeEvent(path: "^TASK.001", value: "A", ts: t0, deviceId: "iPad-A", seq: 0)
        let e2 = makeEvent(path: "^TASK.001", value: "B", ts: t1, deviceId: "iPad-B", seq: 0)
        let e3 = makeEvent(path: "^TASK.002", value: "C", ts: t0, deviceId: "iPad-C", seq: 0)

        let deviceA = ConflictResolver.globalOrder([e1, e2, e3])
        let deviceB = ConflictResolver.globalOrder([e3, e1, e2])
        let deviceC = ConflictResolver.globalOrder([e2, e3, e1])

        // Alle drei Geräte müssen dieselbe Reihenfolge berechnen
        for i in 0..<3 {
            XCTAssertEqual(deviceA[i].id, deviceB[i].id)
            XCTAssertEqual(deviceB[i].id, deviceC[i].id)
        }
    }

    // MARK: - Conflict Detection

    func testDetectConflictsWithin5SecondWindow() {
        let events = [
            makeEvent(path: "^TASK.001.STATUS", value: "OPEN", ts: t0, deviceId: "A", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "DONE", ts: t2, deviceId: "B", seq: 1),
        ]

        let conflicts = ConflictResolver.detectConflicts(in: events)

        XCTAssertEqual(conflicts.count, 1, "2 Events auf gleichen Pfad innerhalb 5s = 1 Konflikt")
    }

    func testNoConflictOutsideWindow() {
        let events = [
            makeEvent(path: "^TASK.001.STATUS", value: "OPEN", ts: t0, deviceId: "A", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "DONE", ts: t10, deviceId: "B", seq: 1),
        ]

        let conflicts = ConflictResolver.detectConflicts(in: events, windowSeconds: 5.0)

        XCTAssertEqual(conflicts.count, 0, "10s Differenz > 5s Window = kein Konflikt")
    }

    func testNoConflictSameDevice() {
        let events = [
            makeEvent(path: "^TASK.001.STATUS", value: "OPEN", ts: t0, deviceId: "SAME", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "DONE", ts: t1, deviceId: "SAME", seq: 1),
        ]

        let conflicts = ConflictResolver.detectConflicts(in: events)

        XCTAssertEqual(conflicts.count, 0, "Gleiches Gerät = kein Konflikt")
    }

    func testNoConflictDifferentPaths() {
        let events = [
            makeEvent(path: "^TASK.001.STATUS", value: "OPEN", ts: t0, deviceId: "A", seq: 0),
            makeEvent(path: "^TASK.002.STATUS", value: "DONE", ts: t1, deviceId: "B", seq: 1),
        ]

        let conflicts = ConflictResolver.detectConflicts(in: events)

        XCTAssertEqual(conflicts.count, 0, "Verschiedene Pfade = kein Konflikt")
    }

    func testDetectMultipleConflicts() {
        let events = [
            makeEvent(path: "^TASK.001.STATUS", value: "A", ts: t0, deviceId: "A", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "B", ts: t1, deviceId: "B", seq: 1),
            makeEvent(path: "^TASK.002.TITLE", value: "X", ts: t0, deviceId: "A", seq: 2),
            makeEvent(path: "^TASK.002.TITLE", value: "Y", ts: t2, deviceId: "C", seq: 3),
        ]

        let conflicts = ConflictResolver.detectConflicts(in: events)

        XCTAssertEqual(conflicts.count, 2, "2 Pfade mit je 2 Events von versch. Geräten = 2 Konflikte")
    }

    func testDetectConflictsCustomWindow() {
        let events = [
            makeEvent(path: "^TASK.001.STATUS", value: "A", ts: t0, deviceId: "A", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "B", ts: t2, deviceId: "B", seq: 1),
        ]

        // 2s Differenz, aber Window ist nur 1s
        let conflicts = ConflictResolver.detectConflicts(in: events, windowSeconds: 1.0)
        XCTAssertEqual(conflicts.count, 0, "2s Differenz > 1s Window")

        // Selbe Events, aber Window ist 3s
        let conflicts2 = ConflictResolver.detectConflicts(in: events, windowSeconds: 3.0)
        XCTAssertEqual(conflicts2.count, 1, "2s Differenz < 3s Window")
    }

    func testConflictAt5Devices() {
        // 5 Geräte schreiben ^TASK.001.STATUS gleichzeitig (±2s)
        let events = [
            makeEvent(path: "^TASK.001.STATUS", value: "V1", ts: t0, deviceId: "iPad-1", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "V2", ts: t1, deviceId: "iPad-2", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "V3", ts: t2, deviceId: "iPad-3", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "V4",
                      ts: Date(timeIntervalSince1970: 1003), deviceId: "iPad-4", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "V5",
                      ts: Date(timeIntervalSince1970: 1004), deviceId: "iPad-5", seq: 0),
        ]

        let conflicts = ConflictResolver.detectConflicts(in: events)

        // Jedes Paar von Events auf gleichem Pfad, verschiedene Geräte, innerhalb 5s
        // 5 choose 2 = 10 Paare
        XCTAssertEqual(conflicts.count, 10, "5 Geräte auf gleichem Pfad innerhalb 5s = 10 Konflikte")

        // Der neueste Timestamp gewinnt bei jedem Konflikt
        for conflict in conflicts {
            XCTAssertGreaterThanOrEqual(
                conflict.winner.ts, conflict.loser.ts,
                "LWW: Winner muss neueren oder gleichen Timestamp haben"
            )
        }
    }

    // MARK: - Edge Cases

    func testEmptyEventsNoConflicts() {
        let conflicts = ConflictResolver.detectConflicts(in: [])
        XCTAssertTrue(conflicts.isEmpty)
    }

    func testSingleEventNoConflict() {
        let events = [makeEvent(path: "^TASK.001.STATUS", value: "OPEN")]
        let conflicts = ConflictResolver.detectConflicts(in: events)
        XCTAssertTrue(conflicts.isEmpty)
    }

    func testGlobalOrderEmptyArray() {
        let sorted = ConflictResolver.globalOrder([])
        XCTAssertTrue(sorted.isEmpty)
    }

    func testGlobalOrderSingleEvent() {
        let event = makeEvent(path: "^TASK.001")
        let sorted = ConflictResolver.globalOrder([event])
        XCTAssertEqual(sorted.count, 1)
        XCTAssertEqual(sorted[0].id, event.id)
    }
}
