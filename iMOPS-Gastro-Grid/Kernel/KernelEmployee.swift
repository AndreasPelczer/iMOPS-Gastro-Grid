//
//  KernelEmployee.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase A: Kernel-native Employee-Repraesentation.
//
//  Liest Employee-Daten aus TheBrain (^USER.{id}.*).
//  Ersetzt @FetchRequest(Employee) in allen Views.
//
//  Phase A erweitert: PIN-Verifikation + CRUD + Telefon/Notiz
//  fuer LoginView + CrewPlanningView Migration.
//
//  Brain-Key-Schema:
//    ^USER.{id}.name     = String
//    ^USER.{id}.rolle    = String (Rolle.rawValue als Int-String)
//    ^USER.{id}.aktiv    = "true"/"false"
//    ^USER.{id}.pinHash  = String (SHA256-Hash der 4-stelligen PIN)
//    ^USER.{id}.telefon  = String
//    ^USER.{id}.notiz    = String
//

import Foundation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "KernelEmployee")

@available(iOS 17.0, *)
struct KernelEmployee: Identifiable, Hashable {
    let id: String       // UUID-String
    let name: String
    let rolle: Rolle
    let aktiv: Bool
    let telefon: String
    let notiz: String

    // Hashable: nur id
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: KernelEmployee, rhs: KernelEmployee) -> Bool { lhs.id == rhs.id }

    // MARK: - Load from Brain

    static func load(id: String) -> KernelEmployee? {
        let brain = TheBrain.shared
        guard let name: String = brain.get("^USER.\(id).name"),
              !name.isEmpty else { return nil }

        let rolleStr: String = brain.get("^USER.\(id).rolle") ?? "1"
        let aktivStr: String = brain.get("^USER.\(id).aktiv") ?? "true"

        let rolle = Rolle(rawValue: Int(rolleStr) ?? 1) ?? .mitarbeiter
        let aktiv = aktivStr == "true"

        return KernelEmployee(
            id: id,
            name: name,
            rolle: rolle,
            aktiv: aktiv,
            telefon: brain.get("^USER.\(id).telefon") ?? "",
            notiz: brain.get("^USER.\(id).notiz") ?? ""
        )
    }

    /// Alle Employees aus dem Brain (^USER.*).
    static func loadAll() -> [KernelEmployee] {
        let brain = TheBrain.shared
        let keys = brain.keys(prefix: "^USER")

        // IDs extrahieren: "^USER.{UUID}.name" → {UUID}
        var seen = Set<String>()
        var ids: [String] = []
        for key in keys {
            let parts = key.split(separator: ".")
            guard parts.count >= 3 else { continue }
            let uid = String(parts[1])
            if !seen.contains(uid) {
                seen.insert(uid)
                ids.append(uid)
            }
        }

        return ids.compactMap { load(id: $0) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Nur aktive Mitarbeiter (fuer Picker-Views).
    static func loadActive() -> [KernelEmployee] {
        loadAll().filter { $0.aktiv }
    }

    /// Nur inaktive Mitarbeiter.
    static func loadInactive() -> [KernelEmployee] {
        loadAll().filter { !$0.aktiv }
    }

    // MARK: - PIN Verification

    /// Hat der Mitarbeiter eine PIN gesetzt?
    var hatPIN: Bool {
        let hash: String? = TheBrain.shared.get("^USER.\(id).pinHash")
        return hash != nil && !(hash?.isEmpty ?? true)
    }

    /// Prueft die eingegebene PIN gegen den gespeicherten Hash.
    func verifyPIN(_ pin: String) -> Bool {
        guard let stored: String = TheBrain.shared.get("^USER.\(id).pinHash"),
              !stored.isEmpty else { return false }
        return EmployeeAuthentication.hashPIN(pin) == stored
    }

    /// Setzt eine neue PIN (wird gehashed gespeichert).
    func setPIN(_ pin: String) {
        let hash = EmployeeAuthentication.hashPIN(pin)
        TheBrain.shared.set("^USER.\(id).pinHash", hash)
    }

    // MARK: - CRUD

    /// Neuen Mitarbeiter im Kernel erstellen.
    @discardableResult
    static func create(
        name: String,
        rolle: Rolle = .mitarbeiter,
        telefon: String = "",
        notiz: String = "",
        pin: String? = nil
    ) -> KernelEmployee {
        let brain = TheBrain.shared
        let uid = UUID().uuidString

        brain.set("^USER.\(uid).name", name)
        brain.set("^USER.\(uid).rolle", String(rolle.rawValue))
        brain.set("^USER.\(uid).aktiv", "true")
        brain.set("^USER.\(uid).telefon", telefon)
        brain.set("^USER.\(uid).notiz", notiz)

        if let pin = pin, pin.count == 4 {
            brain.set("^USER.\(uid).pinHash", EmployeeAuthentication.hashPIN(pin))
        }

        brain.auditTrail?.log(
            action: "EMPLOYEE_CREATED",
            userId: uid,
            details: "Name: \(name), Rolle: \(rolle.displayName)",
            actorType: "system",
            result: "OK"
        )

        return KernelEmployee(
            id: uid,
            name: name,
            rolle: rolle,
            aktiv: true,
            telefon: telefon,
            notiz: notiz
        )
    }

    /// Mitarbeiter-Daten aktualisieren.
    static func update(
        id: String,
        name: String? = nil,
        rolle: String? = nil,
        telefon: String? = nil,
        notiz: String? = nil
    ) {
        let brain = TheBrain.shared
        if let v = name { brain.set("^USER.\(id).name", v) }
        if let v = rolle { brain.set("^USER.\(id).rolle", v) }
        if let v = telefon { brain.set("^USER.\(id).telefon", v) }
        if let v = notiz { brain.set("^USER.\(id).notiz", v) }
    }

    /// Aktiv-Status setzen.
    static func setActive(id: String, active: Bool) {
        TheBrain.shared.set("^USER.\(id).aktiv", active ? "true" : "false")
    }

    /// Mitarbeiter loeschen (mit Kaskade: Zuordnungen mitraeumen).
    static func delete(id: String) {
        let brain = TheBrain.shared

        // 1. Verwaiste Zuordnungen finden und loeschen
        let zuordnungKeys = brain.keys(prefix: "^ZUORDNUNG.")
        var geloeschteZuordnungen = 0
        var seenPrefixes = Set<String>()

        for key in zuordnungKeys {
            let parts = key.components(separatedBy: ".")
            // ^ZUORDNUNG.{schrittID}.{employeeID}.field
            guard parts.count >= 4, parts[2] == id else { continue }
            let prefix = "^ZUORDNUNG.\(parts[1]).\(parts[2])"
            guard !seenPrefixes.contains(prefix) else { continue }
            seenPrefixes.insert(prefix)
            brain.killTree(prefix: prefix)
            geloeschteZuordnungen += 1
        }

        // 2. User-Daten loeschen
        brain.killTree(prefix: "^USER.\(id)")

        if geloeschteZuordnungen > 0 {
            logger.debug("Kaskade — \(geloeschteZuordnungen) Zuordnungen fuer \(id) mitgeloescht.")
        }

        brain.auditTrail?.log(
            action: "EMPLOYEE_DELETED",
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "Mitarbeiter \(id) geloescht. \(geloeschteZuordnungen) Zuordnungen kaskadiert.",
            actorType: "user",
            objectType: "Employee",
            objectId: id,
            result: "OK"
        )
    }

    // MARK: - Queries

    /// Anzahl offener Jobs fuer einen Mitarbeiter (aus ^TASK.*).
    var openJobCount: Int {
        guard !name.isEmpty else { return 0 }
        return KernelAuftrag.loadActive().filter { $0.employeeName == name }.count
    }

    /// Offene Jobs fuer einen Mitarbeiter laden.
    func loadOpenJobs() -> [KernelAuftrag] {
        guard !name.isEmpty else { return [] }
        return KernelAuftrag.loadActive().filter { $0.employeeName == name }
    }

    // MARK: - Display Helpers

    var initialen: String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    var employeeName: String { name }

    var rolleDisplayName: String { rolle.displayName }

    var rolleColor: String {
        switch rolle {
        case .mitarbeiter: return "blue"
        case .schichtleiter: return "orange"
        case .dispatcher: return "purple"
        case .admin: return "red"
        }
    }
}
