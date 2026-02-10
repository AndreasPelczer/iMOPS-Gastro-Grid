//
//  ReplayerTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 2, Welle 1: Boot-Pfad-Tests
//  Testet: Replayer — Event-Replay in RAMState
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class ReplayerTests: XCTestCase {

    var replayer: Replayer!

    override func setUp() {
        super.setUp()
        replayer = Replayer()
    }

    override func tearDown() {
        replayer = nil
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeEvent(
        type: iMOPSEventType,
        path: String,
        value: String? = nil,
        ts: Date = Date(),
        seq: Int = 0
    ) -> iMOPSEvent {
        iMOPSEvent(
            ts: ts,
            type: type,
            path: path,
            value: value,
            userId: "TEST",
            deviceId: "TEST-DEVICE",
            sequenceNumber: seq
        )
    }

    // MARK: - Full Replay

    func testFullReplayRestoresState() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "Mise en Place", seq: 0),
            makeEvent(type: .set, path: "^TASK.001.STATUS", value: "OPEN", seq: 1),
            makeEvent(type: .set, path: "^TASK.002.TITLE", value: "Service", seq: 2),
        ]

        let state = replayer.replay(events: events, mode: .full)

        XCTAssertEqual(state.get(path: "^TASK.001.TITLE"), "Mise en Place")
        XCTAssertEqual(state.get(path: "^TASK.001.STATUS"), "OPEN")
        XCTAssertEqual(state.get(path: "^TASK.002.TITLE"), "Service")
        XCTAssertEqual(state.count, 3)
    }

    func testReplayEmptyEventsProducesEmptyState() {
        let state = replayer.replay(events: [], mode: .full)
        XCTAssertEqual(state.count, 0)
        XCTAssertTrue(state.allKeys.isEmpty)
    }

    // MARK: - Set

    func testReplaySetAppliesCorrectly() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "Test", seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertEqual(state.get(path: "^TASK.001.TITLE"), "Test")
    }

    func testReplaySetOverwritesPreviousValue() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "Alt", seq: 0),
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "Neu", seq: 1),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertEqual(state.get(path: "^TASK.001.TITLE"), "Neu")
        XCTAssertEqual(state.count, 1)
    }

    func testReplaySetWithNilValueIsIgnored() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: nil, seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertNil(state.get(path: "^TASK.001.TITLE"))
        XCTAssertEqual(state.count, 0)
    }

    // MARK: - Kill

    func testReplayKillRemovesKey() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "Test", seq: 0),
            makeEvent(type: .kill, path: "^TASK.001.TITLE", seq: 1),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertNil(state.get(path: "^TASK.001.TITLE"))
        XCTAssertEqual(state.count, 0)
    }

    func testReplayKillNonExistentKeyIsNoop() {
        let events = [
            makeEvent(type: .kill, path: "^TASK.999.TITLE", seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertEqual(state.count, 0)
    }

    // MARK: - KillTree

    func testReplayKillTreeRemovesPrefix() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "A", seq: 0),
            makeEvent(type: .set, path: "^TASK.001.STATUS", value: "OPEN", seq: 1),
            makeEvent(type: .set, path: "^TASK.002.TITLE", value: "B", seq: 2),
            makeEvent(type: .killTree, path: "^TASK.001", seq: 3),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertNil(state.get(path: "^TASK.001.TITLE"))
        XCTAssertNil(state.get(path: "^TASK.001.STATUS"))
        XCTAssertEqual(state.get(path: "^TASK.002.TITLE"), "B")
        XCTAssertEqual(state.count, 1)
    }

    // MARK: - NavGoto

    func testReplayNavGotoSetsLocation() {
        let events = [
            makeEvent(type: .navGoto, path: "ignored", value: "BRIGADE_SELECT", seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertEqual(state.get(path: "^NAV.LOCATION"), "BRIGADE_SELECT")
    }

    func testReplayNavGotoWithNilValueIsIgnored() {
        let events = [
            makeEvent(type: .navGoto, path: "ignored", value: nil, seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertNil(state.get(path: "^NAV.LOCATION"))
    }

    // MARK: - UntilDate

    func testReplayUntilDateStopsAtBoundary() {
        let t0 = Date(timeIntervalSince1970: 1000)
        let t1 = Date(timeIntervalSince1970: 2000)
        let t2 = Date(timeIntervalSince1970: 3000)
        let cutoff = Date(timeIntervalSince1970: 2500)

        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "A", ts: t0, seq: 0),
            makeEvent(type: .set, path: "^TASK.002.TITLE", value: "B", ts: t1, seq: 1),
            makeEvent(type: .set, path: "^TASK.003.TITLE", value: "C", ts: t2, seq: 2),
        ]
        let state = replayer.replay(events: events, mode: .untilDate(cutoff))

        XCTAssertEqual(state.get(path: "^TASK.001.TITLE"), "A")
        XCTAssertEqual(state.get(path: "^TASK.002.TITLE"), "B")
        XCTAssertNil(state.get(path: "^TASK.003.TITLE"))
        XCTAssertEqual(state.count, 2)
    }

    func testReplayUntilDateIncludesExactMatch() {
        let t0 = Date(timeIntervalSince1970: 1000)
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "A", ts: t0, seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .untilDate(t0))
        XCTAssertEqual(state.get(path: "^TASK.001.TITLE"), "A")
    }

    // MARK: - UntilEventCount

    func testReplayUntilCountLimitsEvents() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "A", seq: 0),
            makeEvent(type: .set, path: "^TASK.002.TITLE", value: "B", seq: 1),
            makeEvent(type: .set, path: "^TASK.003.TITLE", value: "C", seq: 2),
        ]
        let state = replayer.replay(events: events, mode: .untilEventCount(2))

        XCTAssertEqual(state.get(path: "^TASK.001.TITLE"), "A")
        XCTAssertEqual(state.get(path: "^TASK.002.TITLE"), "B")
        XCTAssertNil(state.get(path: "^TASK.003.TITLE"))
    }

    func testReplayUntilCountZeroProducesEmptyState() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "A", seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .untilEventCount(0))
        XCTAssertEqual(state.count, 0)
    }

    func testReplayUntilCountNegativeProducesEmptyState() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "A", seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .untilEventCount(-5))
        XCTAssertEqual(state.count, 0)
    }

    func testReplayUntilCountExceedingEventsReturnsAll() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "A", seq: 0),
        ]
        let state = replayer.replay(events: events, mode: .untilEventCount(100))
        XCTAssertEqual(state.count, 1)
    }

    // MARK: - Complex Scenarios

    func testReplaySetThenKillTreeThenReSet() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "A", seq: 0),
            makeEvent(type: .set, path: "^TASK.001.STATUS", value: "OPEN", seq: 1),
            makeEvent(type: .killTree, path: "^TASK.001", seq: 2),
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "B", seq: 3),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertEqual(state.get(path: "^TASK.001.TITLE"), "B")
        XCTAssertNil(state.get(path: "^TASK.001.STATUS"))
        XCTAssertEqual(state.count, 1)
    }

    func testReplayMultipleNamespaces() {
        let events = [
            makeEvent(type: .set, path: "^TASK.001.TITLE", value: "Job", seq: 0),
            makeEvent(type: .set, path: "^EINSATZ.E1.name", value: "Service", seq: 1),
            makeEvent(type: .set, path: "^USER.U1.name", value: "Max", seq: 2),
            makeEvent(type: .navGoto, path: "", value: "DASHBOARD", seq: 3),
        ]
        let state = replayer.replay(events: events, mode: .full)
        XCTAssertEqual(state.get(path: "^TASK.001.TITLE"), "Job")
        XCTAssertEqual(state.get(path: "^EINSATZ.E1.name"), "Service")
        XCTAssertEqual(state.get(path: "^USER.U1.name"), "Max")
        XCTAssertEqual(state.get(path: "^NAV.LOCATION"), "DASHBOARD")
        XCTAssertEqual(state.count, 4)
    }
}
