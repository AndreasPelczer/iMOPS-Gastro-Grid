//
//  Rolle.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.0: Rollenmodell
//  mitarbeiter < schichtleiter < dispatcher < admin
//

import Foundation

/// Phase 7 Rollenmodell: Wer darf was?
/// Comparable ermoeglicht einfache Rechte-Pruefung: rolle >= .dispatcher
enum Rolle: Int, Comparable, CaseIterable, Codable, Identifiable {
    case mitarbeiter = 1
    case schichtleiter = 2
    case dispatcher = 3
    case admin = 4

    var id: Int { rawValue }

    static func < (lhs: Rolle, rhs: Rolle) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var displayName: String {
        switch self {
        case .mitarbeiter: return "Mitarbeiter"
        case .schichtleiter: return "Schichtleiter"
        case .dispatcher: return "Dispatcher"
        case .admin: return "Admin"
        }
    }

    var sfSymbol: String {
        switch self {
        case .mitarbeiter: return "person.fill"
        case .schichtleiter: return "person.badge.key.fill"
        case .dispatcher: return "app.badge.checkmark"
        case .admin: return "crown.fill"
        }
    }

    /// Mapping zu AppSession.Role (Abwaertskompatibilitaet)
    var appSessionRole: AppSession.Role {
        switch self {
        case .mitarbeiter: return .crew
        case .schichtleiter: return .dispatcher
        case .dispatcher: return .dispatcher
        case .admin: return .director
        }
    }

    /// Erstellt Rolle aus String (CoreData kompatibel)
    init?(string: String) {
        switch string.lowercased() {
        case "mitarbeiter", "crew": self = .mitarbeiter
        case "schichtleiter": self = .schichtleiter
        case "dispatcher": self = .dispatcher
        case "admin", "director": self = .admin
        default: return nil
        }
    }

    /// String-Darstellung fuer CoreData/TheBrain
    var stringValue: String {
        switch self {
        case .mitarbeiter: return "mitarbeiter"
        case .schichtleiter: return "schichtleiter"
        case .dispatcher: return "dispatcher"
        case .admin: return "admin"
        }
    }

    /// Darf diese Rolle Einsaetze erstellen und MAs zuweisen?
    var kannZuweisen: Bool {
        self >= .dispatcher
    }

    /// Darf innerhalb eines eigenen Events umverteilen?
    var kannUmverteilen: Bool {
        self >= .schichtleiter
    }
}
