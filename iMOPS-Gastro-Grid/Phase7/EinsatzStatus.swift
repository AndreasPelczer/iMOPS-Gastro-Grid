//
//  EinsatzStatus.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.4: Aggregierter Status fuer Einsaetze (Phase 7 "Events")
//  Berechnet sich automatisch aus den Arbeitsschritt-Status.
//

import SwiftUI

/// Aggregierter Status eines Einsatzes.
/// Wird aus den Status der enthaltenen Arbeitsschritte berechnet.
enum EinsatzStatus: String, CaseIterable, Codable, Identifiable {
    case geplant = "geplant"
    case laeuft = "laeuft"
    case abgeschlossen = "abgeschlossen"
    case kritisch = "kritisch"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .geplant: return "Geplant"
        case .laeuft: return "Laeuft"
        case .abgeschlossen: return "Abgeschlossen"
        case .kritisch: return "Kritisch"
        }
    }

    var emoji: String {
        switch self {
        case .geplant: return "\u{26AA}"
        case .laeuft: return "\u{1F7E1}"
        case .abgeschlossen: return "\u{1F7E2}"
        case .kritisch: return "\u{1F534}"
        }
    }

    var color: Color {
        switch self {
        case .geplant: return .gray
        case .laeuft: return .yellow
        case .abgeschlossen: return .green
        case .kritisch: return .red
        }
    }

    var sfSymbol: String {
        switch self {
        case .geplant: return "calendar"
        case .laeuft: return "play.circle.fill"
        case .abgeschlossen: return "checkmark.circle.fill"
        case .kritisch: return "exclamationmark.triangle.fill"
        }
    }

    /// Berechnet den aggregierten Einsatz-Status aus einer Liste von Schritt-Status.
    static func berechne(aus schrittStatus: [ArbeitsschrittStatus], hatBlocker: Bool = false) -> EinsatzStatus {
        guard !schrittStatus.isEmpty else { return .geplant }

        let alleErledigt = schrittStatus.allSatisfy {
            $0 == .erledigt || $0 == .abgenommen
        }
        if alleErledigt { return .abgeschlossen }

        if hatBlocker { return .kritisch }

        let hatAktive = schrittStatus.contains { $0 == .inArbeit || $0 == .angenommen }
        if hatAktive { return .laeuft }

        return .geplant
    }
}
