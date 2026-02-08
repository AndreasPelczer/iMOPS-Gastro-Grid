//
//  UserErfahrung.swift
//  iMOPS-Gastro-Grid
//
//  Phase 6.5: Progressive Freischaltung + Rollen-Sichtbarkeit
//  Stufe basiert auf abgeschlossenen Aktionen (TheBrain).
//  SichtbarkeitManager steuert, welche Module sichtbar sind.
//

import Foundation
import SwiftUI
import Observation

// MARK: - Erfahrungsstufe

enum Stufe: Int, Comparable, CaseIterable {
    case neu = 0
    case anfaenger = 1
    case vertraut = 2
    case routiniert = 3
    case vollstaendig = 4

    static func < (lhs: Stufe, rhs: Stufe) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var titel: String {
        switch self {
        case .neu: return "Neu"
        case .anfaenger: return "Anfänger"
        case .vertraut: return "Vertraut"
        case .routiniert: return "Routiniert"
        case .vollstaendig: return "Vollständig"
        }
    }

    var sfSymbol: String {
        switch self {
        case .neu: return "star"
        case .anfaenger: return "star.leadinghalf.filled"
        case .vertraut: return "star.fill"
        case .routiniert: return "star.circle.fill"
        case .vollstaendig: return "crown.fill"
        }
    }

    /// Schwellenwerte: Anzahl abgeschlossener Aktionen → Stufe
    static func from(actionsCompleted: Int) -> Stufe {
        switch actionsCompleted {
        case 0: return .neu
        case 1...2: return .anfaenger
        case 3...4: return .vertraut
        case 5...9: return .routiniert
        default: return .vollstaendig
        }
    }
}

// MARK: - Rollen-Sichtbarkeit

/// Bestimmt, ob eine Funktion für die aktuelle Rolle sichtbar ist.
/// crew = Level 1 (Koch), dispatcher = Level 2 (Schichtleiter), director = Level 3 (Admin)
extension AppSession.Role {
    var level: Int {
        switch self {
        case .crew: return 1
        case .dispatcher: return 2
        case .director: return 3
        }
    }
}

// MARK: - SichtbarkeitManager

@available(iOS 17.0, *)
@Observable
final class SichtbarkeitManager {
    private let brain = TheBrain.shared

    /// Aktuelle Stufe des Users (basiert auf abgeschlossenen Aktionen)
    var stufe: Stufe = .neu

    /// Ist der Betrieb-Setup abgeschlossen?
    var setupComplete: Bool = false

    /// Ist der First-Run-Hinweis bereits angezeigt/dismissed?
    var firstRunDone: Bool = false

    func refresh() {
        let actions: Int = brain.get("^USER.DEFAULT.ACTIONS_COMPLETED") ?? 0
        stufe = Stufe.from(actionsCompleted: actions)

        let setupFlag: String? = brain.get("^BETRIEB.SETUP.COMPLETE")
        setupComplete = (setupFlag == "true")

        let firstRunFlag: String? = brain.get("^USER.DEFAULT.FIRST_RUN_DONE")
        firstRunDone = (firstRunFlag == "true")
    }

    /// Zählt eine abgeschlossene Aktion hoch
    func recordAction() {
        let current: Int = brain.get("^USER.DEFAULT.ACTIONS_COMPLETED") ?? 0
        brain.set("^USER.DEFAULT.ACTIONS_COMPLETED", current + 1)
        refresh()
    }

    func markFirstRunDone() {
        brain.set("^USER.DEFAULT.FIRST_RUN_DONE", "true")
        firstRunDone = true
    }

    func markSetupComplete() {
        brain.set("^BETRIEB.SETUP.COMPLETE", "true")
        setupComplete = true
    }

    /// Prüft ob eine Funktion für die Rolle freigeschaltet ist
    func isVisible(minRole: AppSession.Role, currentRole: AppSession.Role) -> Bool {
        currentRole.level >= minRole.level
    }
}

// MARK: - ViewModifier: Rollen-Gate

/// Blendet eine View aus, wenn die Rolle nicht ausreicht.
struct RollenGate: ViewModifier {
    let minRole: AppSession.Role
    @Environment(AppSession.self) private var session

    func body(content: Content) -> some View {
        if session.role.level >= minRole.level {
            content
        }
    }
}

extension View {
    /// Zeigt die View nur, wenn die aktuelle Rolle mindestens `minRole` ist.
    func sichtbarAb(_ minRole: AppSession.Role) -> some View {
        modifier(RollenGate(minRole: minRole))
    }
}
