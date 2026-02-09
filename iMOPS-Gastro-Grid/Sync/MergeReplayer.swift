//
//  MergeReplayer.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: Replay für Events von mehreren Geräten.
//
//  Unterschied zum normalen Replayer:
//  - Replayer: Spielt lokale Events in lokaler Reihenfolge ab (sequenceNumber)
//  - MergeReplayer: Sortiert Events von ALLEN Geräten in globale Reihenfolge
//    und wendet Conflict Resolution an
//
//  Der originale Replayer wird NICHT verändert — er funktioniert weiterhin
//  für Single-Device-Replay und Time-Travel.
//
//  MergeReplayer nutzt:
//  - ConflictResolver.globalOrder() für deterministische Sortierung
//  - ConflictResolver.resolve() für Pfad-Konflikte
//  - RAMState für die State-Berechnung (wie der originale Replayer)
//

import Foundation

/// Ergebnis eines Multi-Device-Replays
struct MergeReplayResult {
    /// Der finale State nach Anwendung aller Events
    let state: RAMState
    /// Alle erkannten und aufgelösten Konflikte
    let conflicts: [ConflictResolution]
    /// Anzahl der verarbeiteten Events
    let eventCount: Int
    /// Anzahl der beteiligten Geräte
    let deviceCount: Int
    /// Events die wegen Konflikt-Auflösung nicht angewandt wurden
    let suppressedEvents: [iMOPSEvent]
}

/// Replayer für Multi-Device Event-Streams.
/// Produziert einen konsistenten State aus Events von mehreren Geräten.
@available(iOS 17.0, *)
final class MergeReplayer {

    /// Replay mit Multi-Device Conflict Resolution.
    ///
    /// 1. Events global sortieren (ts → deviceId → sequenceNumber)
    /// 2. Konflikte erkennen und auflösen
    /// 3. Gewinner-Events anwenden, Verlierer-Events unterdrücken
    /// 4. RAMState zurückgeben
    func replay(events: [iMOPSEvent], mode: ReplayMode = .full) -> MergeReplayResult {
        // 1. Nach ReplayMode filtern
        let filtered: [iMOPSEvent] = {
            switch mode {
            case .full:
                return events
            case .untilDate(let date):
                return events.filter { $0.ts <= date }
            case .untilEventCount(let n):
                return Array(events.prefix(max(0, n)))
            }
        }()

        // 2. Global sortieren
        let sorted = ConflictResolver.globalOrder(filtered)

        // 3. Konflikte erkennen
        let conflicts = ConflictResolver.detectConflicts(in: sorted)
        let suppressedIds = Set(conflicts.map { $0.loser.id })

        // 4. State aufbauen (unterdrückte Events überspringen)
        let state = RAMState()
        var suppressedEvents: [iMOPSEvent] = []

        for event in sorted {
            if suppressedIds.contains(event.id) {
                suppressedEvents.append(event)
                continue
            }
            apply(event, to: state)
        }

        // 5. Statistik
        let devices = Set(filtered.map { $0.deviceId })

        return MergeReplayResult(
            state: state,
            conflicts: conflicts,
            eventCount: sorted.count,
            deviceCount: devices.count,
            suppressedEvents: suppressedEvents
        )
    }

    /// Multi-Device Diff: Vergleicht den State mit und ohne Events eines bestimmten Geräts.
    /// "Was hat iPad-2 verändert?"
    func deviceImpact(events: [iMOPSEvent], deviceId: String) -> StateDiff {
        // State mit allen Events
        let fullResult = replay(events: events)

        // State ohne Events des Ziel-Geräts
        let withoutDevice = events.filter { $0.deviceId != deviceId }
        let reducedResult = replay(events: withoutDevice)

        return StateDiff.between(old: reducedResult.state, new: fullResult.state)
    }

    // MARK: - Private

    private func apply(_ ev: iMOPSEvent, to state: RAMState) {
        switch ev.eventType {
        case .set:
            guard let v = ev.value else { return }
            state.set(path: ev.path, value: v)

        case .kill:
            state.kill(path: ev.path)

        case .killTree:
            state.killTree(prefix: ev.path)

        case .navGoto:
            guard let v = ev.value else { return }
            state.set(path: "^NAV.LOCATION", value: v)
        }
    }
}
