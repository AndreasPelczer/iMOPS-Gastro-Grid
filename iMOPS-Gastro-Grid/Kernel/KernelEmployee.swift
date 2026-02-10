//
//  KernelEmployee.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase A: Kernel-native Employee-Repräsentation.
//
//  Liest Employee-Daten aus TheBrain (^USER.{id}.*).
//  Ersetzt @FetchRequest(Employee) in Phase 7 Views.
//
//  LoginView + CrewPlanningView bleiben auf CoreData (PIN-Sicherheit + CRUD).
//

import Foundation

@available(iOS 17.0, *)
struct KernelEmployee: Identifiable, Hashable {
    let id: String       // UUID-String
    let name: String
    let rolle: Rolle
    let aktiv: Bool

    // MARK: - Load from Brain

    static func load(id: String) -> KernelEmployee? {
        let brain = TheBrain.shared
        guard let name: String = brain.get("^USER.\(id).name"),
              !name.isEmpty else { return nil }

        let rolleStr: String = brain.get("^USER.\(id).rolle") ?? "1"
        let aktivStr: String = brain.get("^USER.\(id).aktiv") ?? "true"

        let rolle = Rolle(rawValue: Int(rolleStr) ?? 1) ?? .mitarbeiter
        let aktiv = aktivStr == "true"

        return KernelEmployee(id: id, name: name, rolle: rolle, aktiv: aktiv)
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

    // MARK: - Display Helpers

    var initialen: String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    var employeeName: String { name }
}
