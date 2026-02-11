//
//  AppSession.swift
//  iMOPS-Gastro-Grid
//
//  Source: test25B (einziges Vorkommen)
//  Created by Andreas Pelczer on 12.01.26.
//


import Foundation
import SwiftUI
import Observation

/// Globale Session: Rolle, Sprache, Login/Benutzer.
@Observable
final class AppSession {

    enum Role: String, CaseIterable, Identifiable {
        case crew
        case dispatcher
        case director

        var id: String { rawValue }

        var title: String {
            switch self {
            case .crew: return "Crew"
            case .dispatcher: return "Dispatcher"
            case .director: return "Director"
            }
        }

        var sfSymbol: String {
            switch self {
            case .crew: return "person.2.fill"
            case .dispatcher: return "app.badge.checkmark"
            case .director: return "crown.fill"
            }
        }
    }

    var role: Role = .crew

    // MARK: - Phase E: Notfall-Modus

    /// True wenn der Notfall-Modus aktiv ist (IT-Ausfall, Integritaetsverletzung)
    var notfallModeActive: Bool {
        get {
            (TheBrain.shared.get("^SYS.NOTFALL_MODUS") as String?) == "true"
        }
        set {
            TheBrain.shared.set("^SYS.NOTFALL_MODUS", newValue ? "true" : "false")
        }
    }

    // MARK: - Phase 7.0: Login-State

    /// Eingeloggter Mitarbeiter (nil = nicht eingeloggt)
    var currentUserID: UUID?
    var currentUserName: String?
    var currentRolle: Rolle?

    var isLoggedIn: Bool { currentUserID != nil }

    /// Login: Setzt Session + TheBrain-Keys
    func login(employeeID: UUID, name: String, rolle: Rolle) {
        currentUserID = employeeID
        currentUserName = name
        currentRolle = rolle
        role = rolle.appSessionRole

        let brain = TheBrain.shared
        let id = employeeID.uuidString
        brain.set("^NAV.ACTIVE_USER", id)
        brain.set("^NAV.ACTIVE_ROLE", rolle.stringValue)
        brain.set("^USER.\(id).name", name)
        brain.set("^USER.\(id).rolle", String(rolle.rawValue))
        brain.set("^USER.\(id).aktiv", "true")
        brain.set("^USER.\(id).loginTime", Date().timeIntervalSince1970)

        brain.auditTrail?.log(
            action: "USER_LOGIN",
            userId: id,
            details: "Rolle: \(rolle.displayName)",
            actorType: "user",
            actorName: name,
            result: "OK"
        )
    }

    /// Logout: Raeumt Session auf
    func logout() {
        if let id = currentUserID?.uuidString {
            let brain = TheBrain.shared
            brain.set("^USER.\(id).aktiv", "false")
            brain.auditTrail?.log(
                action: "USER_LOGOUT",
                userId: id,
                actorType: "user",
                actorName: currentUserName ?? "?",
                result: "OK"
            )
            brain.kill("^NAV.ACTIVE_USER")
            brain.kill("^NAV.ACTIVE_ROLE")
        }
        currentUserID = nil
        currentUserName = nil
        currentRolle = nil
        role = .crew
    }

    // Optional: Sprache wie in GastroGrid gedacht – kann spaeter ausgebaut werden
    var languageCode: String = "de" {
        didSet { locale = Locale(identifier: languageCode) }
    }
    var locale: Locale = Locale(identifier: "de")
}
