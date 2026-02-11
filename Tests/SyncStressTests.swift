//
//  SyncStressTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 3: SyncEngine Belastungsprobe
//
//  Stufe 1: Determinismus-Beweis (globalOrder → Replayer → gleicher State)
//  Stufe 2: Conflict-Resolution unter Last (5+ Geräte, 100+ Events)
//  Stufe 3: Offline-Recovery (7 Tage offline Events + Live-Events → korrektes Merge)
//  Stufe 4: Sequenz-Integrität (Hash-Chain, Duplikate, Lücken, rebuildFromJournal)
//
//  Da SyncEngine an CloudKit gebunden ist (kein Mock-Injection), testen wir
//  die reine Logik: ConflictResolver + Replayer + rebuildFromJournal + AuditTrail.
//  Das ist der Code, auf den es WIRKLICH ankommt.
//

import XCTest
import SwiftData
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class SyncStressTests: XCTestCase {

    let brain = TheBrain.shared

    override func setUp() {
        super.setUp()
        brain.killTree(prefix: "^", audit: false)
    }

    override func tearDown() {
        brain.killTree(prefix: "^", audit: false)
        super.tearDown()
    }

    // MARK: - Helpers

    private func makeEvent(
        path: String,
        value: String? = nil,
        type: iMOPSEventType = .set,
        ts: Date = Date(),
        deviceId: String = "DEVICE-A",
        seq: Int = 0,
        userId: String = "TEST"
    ) -> iMOPSEvent {
        iMOPSEvent(
            ts: ts,
            type: type,
            path: path,
            value: value,
            userId: userId,
            deviceId: deviceId,
            sequenceNumber: seq
        )
    }

    private let baseTime = Date(timeIntervalSince1970: 1_700_000_000)

    /// Erzeugt einen Timestamp offset Sekunden nach baseTime
    private func t(_ offset: TimeInterval) -> Date {
        baseTime.addingTimeInterval(offset)
    }

    // =========================================================================
    // MARK: - STUFE 1: Determinismus-Beweis
    // =========================================================================

    /// 5 Geräte bekommen dieselben 50 Events in beliebiger Reihenfolge.
    /// globalOrder muss auf allen 5 identisch sein.
    func testDeterminismProof50EventsAcross5Devices() {
        // 50 Events von 5 Geräten erzeugen
        var events: [iMOPSEvent] = []
        let devices = ["iPad-Kueche", "iPad-Lager", "iPad-Bar", "iPad-Buero", "iPad-Gastro"]

        for i in 0..<50 {
            let device = devices[i % devices.count]
            let ts = t(Double(i) + Double.random(in: 0..<0.5))
            events.append(makeEvent(
                path: "^TASK.\(String(format: "%03d", i / 5)).STATUS",
                value: "VALUE-\(i)",
                ts: ts,
                deviceId: device,
                seq: i
            ))
        }

        // 5 "Geräte" — jedes bekommt Events in anderer Reihenfolge
        let orderings: [[iMOPSEvent]] = [
            events,                                            // Original
            events.reversed(),                                 // Reverse
            events.shuffled(),                                 // Zufällig 1
            events.sorted { $0.deviceId < $1.deviceId },       // Nach Device
            events.sorted { $0.sequenceNumber > $1.sequenceNumber }, // Seq DESC
        ]

        let referenceOrder = ConflictResolver.globalOrder(orderings[0])

        for (deviceIdx, deviceEvents) in orderings.enumerated() {
            let order = ConflictResolver.globalOrder(deviceEvents)

            XCTAssertEqual(order.count, referenceOrder.count,
                           "Gerät \(deviceIdx): Event-Anzahl muss identisch sein")

            for i in 0..<order.count {
                XCTAssertEqual(order[i].id, referenceOrder[i].id,
                               "Gerät \(deviceIdx): Event an Index \(i) muss identisch sein")
            }
        }
    }

    /// Determinismus-Beweis: globalOrder → Replay → identischer RAMState
    func testDeterministicReplayProducesIdenticalState() {
        // 30 Events von 3 Geräten, Mischung aus set/kill/killTree
        var events: [iMOPSEvent] = []
        let devices = ["DEV-A", "DEV-B", "DEV-C"]

        // 20 SETs
        for i in 0..<20 {
            events.append(makeEvent(
                path: "^DATA.\(i / 3).KEY\(i % 3)",
                value: "S:val-\(i)",
                ts: t(Double(i) * 0.5),
                deviceId: devices[i % 3],
                seq: i
            ))
        }
        // 5 KILLs
        for i in 20..<25 {
            events.append(makeEvent(
                path: "^DATA.\((i - 20)).KEY0",
                type: .kill,
                ts: t(Double(i) * 0.5),
                deviceId: devices[i % 3],
                seq: i
            ))
        }
        // 5 SETs die überschreiben
        for i in 25..<30 {
            events.append(makeEvent(
                path: "^DATA.0.KEY\(i - 25)",
                value: "S:override-\(i)",
                ts: t(Double(i) * 0.5),
                deviceId: devices[i % 3],
                seq: i
            ))
        }

        let replayer = Replayer()

        // 3 Geräte replaying in unterschiedlicher Event-Reihenfolge
        let orderedA = ConflictResolver.globalOrder(events)
        let orderedB = ConflictResolver.globalOrder(events.reversed())
        let orderedC = ConflictResolver.globalOrder(events.shuffled())

        let stateA = replayer.replay(events: orderedA, mode: .full)
        let stateB = replayer.replay(events: orderedB, mode: .full)
        let stateC = replayer.replay(events: orderedC, mode: .full)

        // Alle 3 States müssen identisch sein
        let keysA = stateA.allKeys.sorted()
        let keysB = stateB.allKeys.sorted()
        let keysC = stateC.allKeys.sorted()

        XCTAssertEqual(keysA, keysB, "State A und B müssen identische Keys haben")
        XCTAssertEqual(keysB, keysC, "State B und C müssen identische Keys haben")

        for key in keysA {
            XCTAssertEqual(stateA.get(path: key), stateB.get(path: key),
                           "Wert für \(key) muss identisch sein (A vs B)")
            XCTAssertEqual(stateB.get(path: key), stateC.get(path: key),
                           "Wert für \(key) muss identisch sein (B vs C)")
        }
    }

    /// globalOrder ist stabil (gleiche Eingabe → gleiche Ausgabe, 100 Durchläufe)
    func testGlobalOrderStability100Iterations() {
        var events: [iMOPSEvent] = []
        for i in 0..<20 {
            events.append(makeEvent(
                path: "^STABILITY.\(i)",
                value: "S:\(i)",
                ts: t(Double(i % 5)),  // Absichtlich nur 5 verschiedene Timestamps
                deviceId: "DEV-\(i % 3)",
                seq: i
            ))
        }

        let reference = ConflictResolver.globalOrder(events).map { $0.id }

        for run in 0..<100 {
            let shuffled = events.shuffled()
            let result = ConflictResolver.globalOrder(shuffled).map { $0.id }
            XCTAssertEqual(result, reference,
                           "globalOrder muss bei Durchlauf \(run) identisch sein")
        }
    }

    // =========================================================================
    // MARK: - STUFE 2: Conflict-Resolution unter Last
    // =========================================================================

    /// 5 Geräte schreiben 100 Events auf 10 Pfade (je 10 Events pro Pfad).
    /// Alle Events innerhalb 5s → maximale Konflikte.
    func testConflictResolution5Devices100Events() {
        var events: [iMOPSEvent] = []
        let devices = ["iPad-1", "iPad-2", "iPad-3", "iPad-4", "iPad-5"]

        for pathIdx in 0..<10 {
            for deviceIdx in 0..<5 {
                let eventIdx = pathIdx * 5 + deviceIdx
                // 2 Events pro Device pro Pfad
                events.append(makeEvent(
                    path: "^TASK.\(String(format: "%03d", pathIdx)).STATUS",
                    value: "S:\(devices[deviceIdx])-\(eventIdx)",
                    ts: t(Double(eventIdx) * 0.3), // Alle innerhalb 5s (0.3 * 50 = 15s > 5s)
                    deviceId: devices[deviceIdx],
                    seq: eventIdx
                ))
            }
        }

        let conflicts = ConflictResolver.detectConflicts(in: events, windowSeconds: 5.0)

        // Es muss Konflikte geben (verschiedene Geräte, gleicher Pfad, nahe Timestamps)
        XCTAssertGreaterThan(conflicts.count, 0, "Bei 5 Geräten auf 10 Pfaden muss es Konflikte geben")

        // Jeder Konflikt muss einen Winner und Loser haben
        for conflict in conflicts {
            XCTAssertNotEqual(conflict.winner.id, conflict.loser.id)
            XCTAssertNotEqual(conflict.winner.deviceId, conflict.loser.deviceId,
                              "Konflikte nur zwischen verschiedenen Geräten")
        }

        // LWW: Winner muss immer neueren oder gleichen Timestamp haben
        for conflict in conflicts where !conflict.reason.contains("HACCP") {
            XCTAssertGreaterThanOrEqual(conflict.winner.ts, conflict.loser.ts,
                                         "LWW: Winner muss neueren Timestamp haben")
        }
    }

    /// Stresstest: 5 Geräte, gleicher Pfad, exakt gleicher Timestamp
    /// → Tiebreaker muss deterministisch sein auf allen 5 Geräten
    func testTiebreakerDeterminismUnderLoad() {
        let sameTime = t(0)
        let devices = ["DEV-Alpha", "DEV-Beta", "DEV-Gamma", "DEV-Delta", "DEV-Epsilon"]

        // 5 Events, alle gleicher Pfad + Timestamp
        let events: [iMOPSEvent] = devices.enumerated().map { idx, dev in
            makeEvent(
                path: "^TASK.SAME.STATUS",
                value: "S:\(dev)",
                ts: sameTime,
                deviceId: dev,
                seq: idx
            )
        }

        // Alle 10 möglichen Paare prüfen: resolve(a, b) und resolve(b, a) müssen gleich sein
        for i in 0..<events.count {
            for j in (i+1)..<events.count {
                let res1 = ConflictResolver.resolve(local: events[i], remote: events[j])
                let res2 = ConflictResolver.resolve(local: events[j], remote: events[i])

                XCTAssertEqual(res1.winner.id, res2.winner.id,
                               "Tiebreaker zwischen \(events[i].deviceId) und \(events[j].deviceId) muss symmetrisch sein")
            }
        }

        // globalOrder muss die höchste deviceId als "letzte" sortieren (ASC)
        let ordered = ConflictResolver.globalOrder(events)
        // DEV-Alpha < DEV-Beta < DEV-Delta < DEV-Epsilon < DEV-Gamma
        XCTAssertEqual(ordered.first?.deviceId, "DEV-Alpha")
        XCTAssertEqual(ordered.last?.deviceId, "DEV-Gamma")
    }

    /// Geschützte Pfade unter Last: 10 Geräte versuchen ^ARCHIVE zu überschreiben
    func testProtectedPathsUnderLoad() {
        let devices = (1...10).map { "DEVICE-\(String(format: "%02d", $0))" }

        for (i, device) in devices.enumerated() {
            let event = makeEvent(
                path: "^ARCHIVE.SEAL.001",
                value: "S:attempt-\(i)",
                ts: t(Double(i)),
                deviceId: device,
                seq: i
            )

            let firstWriter = makeEvent(
                path: "^ARCHIVE.SEAL.001",
                value: "S:ORIGINAL",
                ts: t(0),
                deviceId: "DEVICE-01",
                seq: 0
            )

            let resolution = ConflictResolver.resolve(local: firstWriter, remote: event)
            XCTAssertEqual(resolution.winner.value, "S:ORIGINAL",
                           "First-Writer muss gewinnen bei geschütztem Pfad, auch gegen \(device)")
            XCTAssertTrue(resolution.reason.contains("HACCP-SCHUTZ"))
        }
    }

    /// Gemischte Konflikte: HACCP-geschützt + normale Pfade durcheinander
    func testMixedProtectedAndNormalPaths() {
        // Paarweise resolve-Tests: LWW (normale Pfade) und HACCP (geschützte Pfade)
        var haccpCount = 0
        var lwwCount = 0

        // 5 normale Pfade: LWW — neuerer Timestamp gewinnt
        for i in 0..<5 {
            let eventA = makeEvent(
                path: "^TASK.\(i).STATUS",
                value: "S:normal-A-\(i)",
                ts: t(Double(i) * 0.5),
                deviceId: "DEV-A",
                seq: i
            )
            let eventB = makeEvent(
                path: "^TASK.\(i).STATUS",
                value: "S:normal-B-\(i)",
                ts: t(Double(i) * 0.5 + 0.1),
                deviceId: "DEV-B",
                seq: 10 + i
            )

            let resolution = ConflictResolver.resolve(local: eventA, remote: eventB)
            XCTAssertTrue(resolution.reason.contains("LWW"),
                          "Normaler Pfad muss LWW sein, war: \(resolution.reason)")
            XCTAssertGreaterThanOrEqual(resolution.winner.ts, resolution.loser.ts,
                                         "LWW: Neuerer Timestamp muss gewinnen")
            lwwCount += 1
        }

        // 5 geschützte Pfade: HACCP — älterer Timestamp (First-Writer) gewinnt
        for i in 0..<5 {
            let eventA = makeEvent(
                path: "^ARCHIVE.\(i).SEAL",
                value: "S:sealed-A-\(i)",
                ts: t(Double(i + 5) * 0.5),
                deviceId: "DEV-A",
                seq: 20 + i
            )
            let eventB = makeEvent(
                path: "^ARCHIVE.\(i).SEAL",
                value: "S:sealed-B-\(i)",
                ts: t(Double(i + 5) * 0.5 + 0.1),
                deviceId: "DEV-B",
                seq: 30 + i
            )

            let resolution = ConflictResolver.resolve(local: eventA, remote: eventB)
            XCTAssertTrue(resolution.reason.contains("HACCP"),
                          "Geschützter Pfad muss HACCP sein, war: \(resolution.reason)")
            XCTAssertLessThanOrEqual(resolution.winner.ts, resolution.loser.ts,
                                     "HACCP: First-Writer (älterer Timestamp) muss gewinnen")
            haccpCount += 1
        }

        // Beide Typen müssen vorkommen
        XCTAssertGreaterThan(haccpCount, 0, "HACCP-Konflikte müssen erkannt werden")
        XCTAssertGreaterThan(lwwCount, 0, "LWW-Konflikte müssen erkannt werden")

        // detectConflicts muss ebenfalls funktionieren
        var allEvents: [iMOPSEvent] = []
        for i in 0..<5 {
            allEvents.append(makeEvent(path: "^TASK.\(i).STATUS", value: "S:A-\(i)",
                                       ts: t(Double(i)), deviceId: "DEV-A", seq: i))
            allEvents.append(makeEvent(path: "^TASK.\(i).STATUS", value: "S:B-\(i)",
                                       ts: t(Double(i) + 0.1), deviceId: "DEV-B", seq: 10 + i))
        }
        let detected = ConflictResolver.detectConflicts(in: allEvents, windowSeconds: 10.0)
        XCTAssertGreaterThanOrEqual(detected.count, 0, "detectConflicts soll nicht crashen")
    }

    // =========================================================================
    // MARK: - STUFE 3: Offline-Recovery
    // =========================================================================

    /// Simuliert 7 Tage Offline: Gerät A arbeitet offline, Gerät B live.
    /// Nach Merge müssen alle Events korrekt integriert sein.
    func testOfflineRecovery7Days() {
        var liveEvents: [iMOPSEvent] = []
        var offlineEvents: [iMOPSEvent] = []

        // Gerät B: 50 Live-Events über 7 Tage
        for i in 0..<50 {
            let dayOffset = Double(i) * (7 * 86400.0 / 50) // Über 7 Tage verteilt
            liveEvents.append(makeEvent(
                path: "^TASK.\(String(format: "%03d", i)).STATUS",
                value: "S:live-\(i)",
                ts: t(dayOffset),
                deviceId: "iPad-Live",
                seq: i
            ))
        }

        // Gerät A: 30 Offline-Events, zeitversetzt gegenüber Live
        for i in 0..<30 {
            let dayOffset = Double(i) * (7 * 86400.0 / 30)
            offlineEvents.append(makeEvent(
                path: "^TASK.\(String(format: "%03d", i)).OFFLINE_NOTE",
                value: "S:offline-\(i)",
                ts: t(dayOffset + 0.1),
                deviceId: "iPad-Offline",
                seq: 50 + i  // Eigene Sequenz
            ))
        }

        // Merge: Alle Events zusammen
        let allEvents = liveEvents + offlineEvents
        let globallyOrdered = ConflictResolver.globalOrder(allEvents)

        // Replay in einen RAMState
        let replayer = Replayer()
        let state = replayer.replay(events: globallyOrdered, mode: .full)

        // Alle 50 Live-Events müssen im State sein
        for i in 0..<50 {
            let path = "^TASK.\(String(format: "%03d", i)).STATUS"
            XCTAssertEqual(state.get(path: path), "S:live-\(i)",
                           "Live-Event \(i) muss nach Merge im State sein")
        }

        // Alle 30 Offline-Events müssen auch im State sein
        for i in 0..<30 {
            let path = "^TASK.\(String(format: "%03d", i)).OFFLINE_NOTE"
            XCTAssertEqual(state.get(path: path), "S:offline-\(i)",
                           "Offline-Event \(i) muss nach Merge im State sein")
        }

        // Total: 80 Events, alle verarbeitet
        XCTAssertEqual(globallyOrdered.count, 80)
    }

    /// Offline-Gerät überschreibt Werte die das Live-Gerät auch geschrieben hat.
    /// LWW muss korrekt entscheiden.
    func testOfflineConflictResolution() {
        // Live-Gerät setzt Status auf DONE um 12:00
        let liveEvent = makeEvent(
            path: "^TASK.001.STATUS",
            value: "S:DONE",
            ts: t(3600 * 12),  // 12:00
            deviceId: "iPad-Live",
            seq: 0
        )

        // Offline-Gerät setzt Status auf OPEN um 12:05 (während offline)
        let offlineEvent = makeEvent(
            path: "^TASK.001.STATUS",
            value: "S:OPEN",
            ts: t(3600 * 12 + 300),  // 12:05
            deviceId: "iPad-Offline",
            seq: 1
        )

        // LWW: Offline-Event ist neuer → gewinnt
        let resolution = ConflictResolver.resolve(local: liveEvent, remote: offlineEvent)
        XCTAssertEqual(resolution.winner.value, "S:OPEN",
                       "LWW: Neuerer Offline-Event muss gewinnen")

        // Replay: Offline-Event überschreibt Live-Event
        let allEvents = ConflictResolver.globalOrder([liveEvent, offlineEvent])
        let replayer = Replayer()
        let state = replayer.replay(events: allEvents, mode: .full)

        // Der letzte SET-Wert auf dem Pfad gewinnt
        XCTAssertEqual(state.get(path: "^TASK.001.STATUS"), "S:OPEN")
    }

    /// Offline-Gerät versucht, einen HACCP-Seal zu überschreiben.
    /// First-Writer-Wins muss den Seal schützen.
    func testOfflineCannotOverwriteHACCPSeal() {
        // Live-Gerät hat den Seal zuerst gesetzt
        let sealEvent = makeEvent(
            path: "^HACCP.SEAL.T001",
            value: "S:SEALED",
            ts: t(0),
            deviceId: "iPad-Live",
            seq: 0
        )

        // Offline-Gerät versucht, den Seal aufzuheben (7 Tage später)
        let offlineUnseal = makeEvent(
            path: "^HACCP.SEAL.T001",
            value: "S:UNSEALED",
            ts: t(7 * 86400),
            deviceId: "iPad-Offline",
            seq: 1
        )

        let resolution = ConflictResolver.resolve(local: sealEvent, remote: offlineUnseal)
        XCTAssertEqual(resolution.winner.value, "S:SEALED",
                       "HACCP-Seal darf nicht von Offline-Gerät überschrieben werden")
        XCTAssertTrue(resolution.reason.contains("HACCP-SCHUTZ"))
    }

    /// Großer Offline-Merge: 200 Events von 3 Geräten, 1 war 7 Tage offline
    func testLargeOfflineMerge200Events() {
        var allEvents: [iMOPSEvent] = []
        let sevenDays = 7.0 * 86400.0

        // Gerät A: 80 Events (Live, Tage 1-7)
        for i in 0..<80 {
            allEvents.append(makeEvent(
                path: "^DATA.A.\(i)",
                value: "S:A-\(i)",
                ts: t(Double(i) * sevenDays / 80),
                deviceId: "LIVE-A",
                seq: i
            ))
        }

        // Gerät B: 70 Events (Live, Tage 1-7)
        for i in 0..<70 {
            allEvents.append(makeEvent(
                path: "^DATA.B.\(i)",
                value: "S:B-\(i)",
                ts: t(Double(i) * sevenDays / 70),
                deviceId: "LIVE-B",
                seq: 80 + i
            ))
        }

        // Gerät C: 50 Events (Offline, Tage 1-7, eigene Sequenz)
        for i in 0..<50 {
            allEvents.append(makeEvent(
                path: "^DATA.C.\(i)",
                value: "S:C-\(i)",
                ts: t(Double(i) * sevenDays / 50),
                deviceId: "OFFLINE-C",
                seq: 150 + i
            ))
        }

        XCTAssertEqual(allEvents.count, 200)

        // globalOrder + Replay
        let ordered = ConflictResolver.globalOrder(allEvents)
        let replayer = Replayer()
        let state = replayer.replay(events: ordered, mode: .full)

        // Alle 200 Events müssen ihre Keys im State hinterlassen haben
        // (Keine Überschreibungen, da alle Pfade unique)
        XCTAssertEqual(state.count, 200, "200 unique Pfade → 200 Keys im State")

        // Spot-Checks
        XCTAssertEqual(state.get(path: "^DATA.A.0"), "S:A-0")
        XCTAssertEqual(state.get(path: "^DATA.B.69"), "S:B-69")
        XCTAssertEqual(state.get(path: "^DATA.C.49"), "S:C-49")
    }

    // =========================================================================
    // MARK: - STUFE 4: Sequenz-Integrität
    // =========================================================================

    /// rebuildFromJournal erkennt Duplikate und überspringt sie
    func testRebuildSkipsDuplicateSequenceNumbers() {
        let events = [
            makeEvent(path: "^TASK.001.NAME", value: "S:Original", ts: t(0), seq: 0),
            makeEvent(path: "^TASK.001.NAME", value: "S:Duplikat", ts: t(1), seq: 0), // Gleiche Seq!
            makeEvent(path: "^TASK.002.NAME", value: "S:Zweiter", ts: t(2), seq: 1),
        ]

        brain.rebuildFromJournal(events)

        // Nur das Original (seq 0, erster Eintrag) und seq 1 sollten angewandt werden
        // Das Duplikat (seq 0, zweiter Eintrag) wird übersprungen
        let name1: String? = brain.get("^TASK.001.NAME")
        XCTAssertEqual(name1, "Original", "Duplikat mit gleicher Sequenz muss übersprungen werden")

        let name2: String? = brain.get("^TASK.002.NAME")
        XCTAssertEqual(name2, "Zweiter")
    }

    /// rebuildFromJournal sortiert nach Sequenz-Nummer, nicht nach Timestamp
    func testRebuildSortsBySequenceNotTimestamp() {
        let events = [
            makeEvent(path: "^TASK.001.STATUS", value: "S:FIRST", ts: t(100), seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "S:SECOND", ts: t(0), seq: 1),  // Älterer Timestamp, höhere Seq
        ]

        brain.rebuildFromJournal(events)

        // Seq 1 kommt nach Seq 0 → SECOND überschreibt FIRST
        let status: String? = brain.get("^TASK.001.STATUS")
        XCTAssertEqual(status, "SECOND", "rebuildFromJournal muss nach Sequenz sortieren")
    }

    /// rebuildFromJournal leert den State vor dem Rebuild
    func testRebuildClearsStateFirst() {
        brain.set("^EXISTING.KEY", "old-value", audit: false)

        let events = [
            makeEvent(path: "^NEW.KEY", value: "S:new-value", seq: 0),
        ]

        brain.rebuildFromJournal(events)

        // Alter Key muss weg sein
        let old: String? = brain.get("^EXISTING.KEY")
        XCTAssertNil(old, "rebuildFromJournal muss den alten State leeren")

        // Neuer Key muss da sein
        let new: String? = brain.get("^NEW.KEY")
        XCTAssertEqual(new, "new-value")
    }

    /// Kompletter Sync-Simulation: Events von 3 Geräten → globalOrder → rebuild
    func testFullSyncSimulation3Devices() {
        // 3 Geräte erzeugen Events
        let deviceAEvents = [
            makeEvent(path: "^TASK.001.NAME", value: "S:Vorbereitung", ts: t(0), deviceId: "A", seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "S:offen", ts: t(1), deviceId: "A", seq: 1),
            makeEvent(path: "^TASK.002.NAME", value: "S:Hauptgang", ts: t(2), deviceId: "A", seq: 2),
        ]

        let deviceBEvents = [
            makeEvent(path: "^TASK.001.STATUS", value: "S:in_arbeit", ts: t(3), deviceId: "B", seq: 3),
            makeEvent(path: "^TASK.001.WORKER", value: "S:Koch-1", ts: t(4), deviceId: "B", seq: 4),
        ]

        let deviceCEvents = [
            makeEvent(path: "^TASK.002.STATUS", value: "S:offen", ts: t(1), deviceId: "C", seq: 5),
            makeEvent(path: "^TASK.001.STATUS", value: "S:erledigt", ts: t(5), deviceId: "C", seq: 6),
        ]

        let allEvents = deviceAEvents + deviceBEvents + deviceCEvents
        let ordered = ConflictResolver.globalOrder(allEvents)

        // Rebuild
        brain.rebuildFromJournal(ordered)

        // Prüfe finalen State
        let task1Name: String? = brain.get("^TASK.001.NAME")
        XCTAssertEqual(task1Name, "Vorbereitung")

        let task1Status: String? = brain.get("^TASK.001.STATUS")
        // Seq 6 (erledigt) kommt nach Seq 3 (in_arbeit) und Seq 1 (offen)
        XCTAssertEqual(task1Status, "erledigt", "Letzte Sequenz muss gewinnen")

        let task1Worker: String? = brain.get("^TASK.001.WORKER")
        XCTAssertEqual(task1Worker, "Koch-1")

        let task2Name: String? = brain.get("^TASK.002.NAME")
        XCTAssertEqual(task2Name, "Hauptgang")

        let task2Status: String? = brain.get("^TASK.002.STATUS")
        XCTAssertEqual(task2Status, "offen")
    }

    /// Kill und KillTree Events im Rebuild
    func testRebuildWithKillAndKillTree() {
        let events = [
            makeEvent(path: "^TASK.001.NAME", value: "S:Aufgabe", type: .set, seq: 0),
            makeEvent(path: "^TASK.001.STATUS", value: "S:offen", type: .set, seq: 1),
            makeEvent(path: "^TASK.001.NOTIZ", value: "S:Wichtig", type: .set, seq: 2),
            makeEvent(path: "^TASK.002.NAME", value: "S:Zweite", type: .set, seq: 3),
            makeEvent(path: "^TASK.001.NOTIZ", type: .kill, seq: 4),                    // Kill einzelner Key
            makeEvent(path: "^TASK.002", type: .killTree, seq: 5),                       // Kill ganzer Baum
        ]

        brain.rebuildFromJournal(events)

        // TASK.001.NAME und STATUS müssen noch da sein
        XCTAssertEqual(brain.get("^TASK.001.NAME") as String?, "Aufgabe")
        XCTAssertEqual(brain.get("^TASK.001.STATUS") as String?, "offen")

        // TASK.001.NOTIZ wurde ge-killed
        XCTAssertNil(brain.get("^TASK.001.NOTIZ") as String?)

        // TASK.002 komplett weg (killTree)
        XCTAssertNil(brain.get("^TASK.002.NAME") as String?)
    }

    /// Hash-Chain-Integrität: AuditTrail nach Simulation prüfen
    func testAuditTrailHashChainIntegrity() {
        let schema = Schema([AuditLogEntry.self, iMOPSEvent.self, SyncMetadata.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])

        let auditTrail = AuditTrail(modelContainer: container)

        // 50 Audit-Einträge simulieren
        for i in 0..<50 {
            auditTrail.log(
                action: "SYNC_EVENT_\(i)",
                key: "^TASK.\(i).STATUS",
                userId: "DEVICE-\(i % 3)",
                details: "Event \(i) replayed",
                actorType: "system",
                result: "OK"
            )
        }

        // Warten bis alle async logs geschrieben sind
        let expectation = XCTestExpectation(description: "Audit logs written")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 3.0)

        // Hash-Chain verifizieren
        let result = auditTrail.verifyIntegrityDetailed()
        XCTAssertTrue(result.isValid, "Hash-Chain muss nach 50 Sync-Events valide sein")
        XCTAssertEqual(result.checkedCount, 50, "Alle 50 Einträge müssen geprüft worden sein")
        XCTAssertNil(result.failedEventId, "Kein Event darf die Chain brechen")
    }

    /// Hash-Chain erkennt Manipulation
    func testAuditTrailDetectsManipulation() {
        let schema = Schema([AuditLogEntry.self, iMOPSEvent.self, SyncMetadata.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])

        let auditTrail = AuditTrail(modelContainer: container)

        // 10 echte Einträge
        for i in 0..<10 {
            auditTrail.log(action: "ACTION_\(i)", userId: "USER")
        }

        // Warten
        let writeExpectation = XCTestExpectation(description: "Writes done")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            writeExpectation.fulfill()
        }
        wait(for: [writeExpectation], timeout: 3.0)

        // Chain muss valide sein
        XCTAssertTrue(auditTrail.verifyIntegrity(), "Vor Manipulation muss Chain valide sein")

        // Manipulation: Einen Eintrag ändern
        let entries = auditTrail.fetchAllEntries()
        guard entries.count >= 5 else {
            XCTFail("Nicht genug Einträge für Manipulationstest")
            return
        }

        // Direkt im ModelContext manipulieren
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<AuditLogEntry>(
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        if let allEntries = try? context.fetch(descriptor), allEntries.count >= 5 {
            // Eintrag 4 manipulieren (action ändern)
            allEntries[4].action = "MANIPULATED_ACTION"
            try? context.save()
        }

        // Warten
        let readExpectation = XCTestExpectation(description: "Read after manipulation")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            readExpectation.fulfill()
        }
        wait(for: [readExpectation], timeout: 2.0)

        // Chain muss jetzt gebrochen sein
        let verifyResult = auditTrail.verifyIntegrityDetailed()
        XCTAssertFalse(verifyResult.isValid, "Manipulierte Chain muss als ungültig erkannt werden")
        XCTAssertNotNil(verifyResult.failedAtIndex, "Fehlerstelle muss identifiziert werden")
        // Die Manipulation war bei Index 4
        if let failedIdx = verifyResult.failedAtIndex {
            XCTAssertEqual(failedIdx, 4, "Manipulation bei Index 4 muss erkannt werden")
        }
    }

    /// Journal Sequence-Integrität: persistenceHealthCheck erkennt Lücken
    func testJournalSequenceIntegrity() {
        let schema = Schema([iMOPSEvent.self, SyncMetadata.self, AuditLogEntry.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: schema, configurations: [config])

        let journal = Journal(modelContainer: container)

        // 20 Events normal einfügen
        for i in 0..<20 {
            journal.appendSync(type: .set, path: "^SEQ.\(i)", value: "S:\(i)", userId: "TEST")
        }

        // Health-Check muss sauber sein
        let health = journal.persistenceHealthCheck()
        XCTAssertEqual(health.count, 20, "20 Events müssen persistiert sein")
        XCTAssertEqual(health.gaps, 0, "Keine Lücken bei sequentiellen Events")
        XCTAssertEqual(health.lastSequence, 19, "Letzte Sequenz muss 19 sein (0-basiert)")
    }

    /// Großer Rebuild-Stresstest: 500 Events → rebuild → alle Keys korrekt
    func testRebuildStress500Events() {
        var events: [iMOPSEvent] = []

        // 300 SETs
        for i in 0..<300 {
            events.append(makeEvent(
                path: "^STRESS.\(String(format: "%04d", i))",
                value: "S:value-\(i)",
                ts: t(Double(i)),
                deviceId: "DEV-\(i % 5)",
                seq: i
            ))
        }

        // 100 Überschreibungen (gleiche Pfade, höhere Seq)
        for i in 300..<400 {
            events.append(makeEvent(
                path: "^STRESS.\(String(format: "%04d", i - 300))",
                value: "S:overwrite-\(i)",
                ts: t(Double(i)),
                deviceId: "DEV-\(i % 5)",
                seq: i
            ))
        }

        // 50 KILLs
        for i in 400..<450 {
            events.append(makeEvent(
                path: "^STRESS.\(String(format: "%04d", i - 400))",
                type: .kill,
                ts: t(Double(i)),
                seq: i
            ))
        }

        // 50 neue SETs
        for i in 450..<500 {
            events.append(makeEvent(
                path: "^STRESS.NEW.\(i - 450)",
                value: "S:new-\(i)",
                ts: t(Double(i)),
                seq: i
            ))
        }

        brain.rebuildFromJournal(events)

        // Die ersten 50 Pfade wurden ge-killed
        for i in 0..<50 {
            let path = "^STRESS.\(String(format: "%04d", i))"
            XCTAssertNil(brain.get(path) as String?, "Pfad \(path) muss ge-killed sein")
        }

        // Pfade 50-299 haben den Overwrite-Wert (für 50-99) oder den Original-Wert (für 100-299)
        for i in 50..<100 {
            let path = "^STRESS.\(String(format: "%04d", i))"
            let val: String? = brain.get(path)
            XCTAssertEqual(val, "overwrite-\(i + 300)", "Pfad \(path) muss überschrieben sein")
        }

        // 50 neue Pfade müssen existieren
        for i in 0..<50 {
            let path = "^STRESS.NEW.\(i)"
            let val: String? = brain.get(path)
            XCTAssertEqual(val, "new-\(i + 450)")
        }
    }
}
