//
//  ConflictResolver.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: Konflikterkennung und -auflösung.
//
//  Strategie: Last-Writer-Wins (LWW)
//  - Primär: Timestamp (ts)
//  - Tiebreaker: DeviceId (lexikographisch) — deterministisch auf allen Geräten
//
//  Warum LWW und nicht CRDT?
//  → In der Gastro-Realität gewinnt die letzte Aktion.
//    Wenn iPad-A einen Task auf DONE setzt und iPad-B 2 Sekunden
//    später auf OPEN, dann IST er OPEN. Das ist kein Konflikt,
//    das ist Realität. LWW bildet das korrekt ab.
//
//  Für kritische HACCP-Pfade (Versiegelung, Temperatur) gilt:
//  → Einmal versiegelt = versiegelt. Kein Überschreiben.
//    Das wird über geschützte Pfade (protectedPaths) gelöst.
//

import Foundation

/// Ergebnis einer Konfliktauflösung
struct ConflictResolution {
    /// Das Event das gewinnt
    let winner: iMOPSEvent
    /// Das Event das verliert (wird trotzdem im Journal behalten, aber nicht angewandt)
    let loser: iMOPSEvent
    /// Grund für die Entscheidung
    let reason: String
}

/// Auflösungsstrategie für Multi-Device-Konflikte
@available(iOS 17.0, *)
enum ConflictResolver {

    // MARK: - Geschützte Pfade (HACCP-kritisch)

    /// Pfade die nach dem ersten SET nicht mehr überschrieben werden dürfen.
    /// "Einmal versiegelt = versiegelt."
    private static let protectedPrefixes: [String] = [
        "^ARCHIVE.",          // Versiegelte HACCP-Records
        "^HACCP.SEAL.",       // Versiegelungs-Marker
    ]

    // MARK: - Resolve

    /// Löst einen Konflikt zwischen zwei Events auf denselben Pfad auf.
    ///
    /// Regeln:
    /// 1. Geschützte Pfade: Erstes Event gewinnt (First-Writer-Wins)
    /// 2. Alles andere: Letztes Event gewinnt (Last-Writer-Wins)
    /// 3. Bei gleichem Timestamp: DeviceId als deterministischer Tiebreaker
    static func resolve(local: iMOPSEvent, remote: iMOPSEvent) -> ConflictResolution {
        // Sicherheit: Geschützte HACCP-Pfade → First-Writer-Wins
        if isProtectedPath(local.path) {
            let first = local.ts <= remote.ts ? local : remote
            let second = first.id == local.id ? remote : local
            return ConflictResolution(
                winner: first,
                loser: second,
                reason: "HACCP-SCHUTZ: Geschützter Pfad \(local.path) — First-Writer-Wins"
            )
        }

        // Standard: Last-Writer-Wins
        if local.ts != remote.ts {
            let winner = local.ts > remote.ts ? local : remote
            let loser = winner.id == local.id ? remote : local
            return ConflictResolution(
                winner: winner,
                loser: loser,
                reason: "LWW: \(winner.deviceId) gewinnt (neuerer Timestamp)"
            )
        }

        // Tiebreaker: DeviceId lexikographisch (deterministisch auf allen Geräten)
        let winner = local.deviceId > remote.deviceId ? local : remote
        let loser = winner.id == local.id ? remote : local
        return ConflictResolution(
            winner: winner,
            loser: loser,
            reason: "LWW-TIEBREAKER: \(winner.deviceId) gewinnt (DeviceId)"
        )
    }

    // MARK: - Merge Sort (Global Event Order)

    /// Sortiert Events von mehreren Geräten in eine deterministische Reihenfolge.
    /// Jedes Gerät das dieselben Events hat, berechnet dieselbe Reihenfolge.
    ///
    /// Sortierung: ts ASC → deviceId ASC → sequenceNumber ASC
    static func globalOrder(_ events: [iMOPSEvent]) -> [iMOPSEvent] {
        events.sorted { a, b in
            if a.ts != b.ts { return a.ts < b.ts }
            if a.deviceId != b.deviceId { return a.deviceId < b.deviceId }
            return a.sequenceNumber < b.sequenceNumber
        }
    }

    /// Erkennt Konflikte in einer global sortierten Event-Liste.
    /// Ein Konflikt = zwei Events von verschiedenen Geräten auf denselben Pfad
    /// innerhalb eines Zeitfensters.
    static func detectConflicts(
        in events: [iMOPSEvent],
        windowSeconds: TimeInterval = 5.0
    ) -> [ConflictResolution] {
        var conflicts: [ConflictResolution] = []

        // Gruppiere nach Pfad
        var byPath: [String: [iMOPSEvent]] = [:]
        for event in events {
            byPath[event.path, default: []].append(event)
        }

        // Suche Konflikte pro Pfad
        for (_, pathEvents) in byPath {
            let sorted = pathEvents.sorted { $0.ts < $1.ts }

            for i in 0..<sorted.count {
                for j in (i + 1)..<sorted.count {
                    let a = sorted[i]
                    let b = sorted[j]

                    // Nur Events von verschiedenen Geräten sind Konflikte
                    guard a.deviceId != b.deviceId else { continue }

                    // Nur innerhalb des Zeitfensters
                    guard b.ts.timeIntervalSince(a.ts) <= windowSeconds else { break }

                    conflicts.append(resolve(local: a, remote: b))
                }
            }
        }

        return conflicts
    }

    // MARK: - Private

    private static func isProtectedPath(_ path: String) -> Bool {
        protectedPrefixes.contains { path.hasPrefix($0) }
    }
}
