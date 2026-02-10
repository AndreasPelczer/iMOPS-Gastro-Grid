//
//  KernelEvent.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase A: Kernel-native Event/Auftrag-Repräsentation.
//
//  Liest Event-Daten aus TheBrain (^AUFTRAG.{id}.*).
//  Ersetzt @FetchRequest(Event) im KernelEinsatzErstellenSheet.
//

import Foundation

@available(iOS 17.0, *)
struct KernelEvent: Identifiable, Hashable {
    let id: String          // CoreData objectID.lastPathComponent
    let titel: String
    let kunde: String
    let prioritaet: String
    let deadline: Date?
    let nummer: String?

    // MARK: - Load from Brain

    static func load(id: String) -> KernelEvent? {
        let brain = TheBrain.shared
        guard let titel: String = brain.get("^AUFTRAG.\(id).titel"),
              !titel.isEmpty else { return nil }

        let kunde: String = brain.get("^AUFTRAG.\(id).kunde") ?? ""
        let prioritaet: String = brain.get("^AUFTRAG.\(id).prioritaet") ?? "normal"
        let nummer: String? = brain.get("^AUFTRAG.\(id).nummer")

        var deadline: Date?
        if let ts: Double = brain.get("^AUFTRAG.\(id).deadline") {
            deadline = Date(timeIntervalSince1970: ts)
        } else if let tsStr: String = brain.get("^AUFTRAG.\(id).deadline"),
                  let ts = Double(tsStr) {
            deadline = Date(timeIntervalSince1970: ts)
        }

        return KernelEvent(
            id: id,
            titel: titel,
            kunde: kunde,
            prioritaet: prioritaet,
            deadline: deadline,
            nummer: nummer
        )
    }

    /// Alle Events/Aufträge aus dem Brain (^AUFTRAG.*).
    static func loadAll() -> [KernelEvent] {
        let brain = TheBrain.shared
        let keys = brain.keys(prefix: "^AUFTRAG")

        // IDs extrahieren: "^AUFTRAG.{ID}.titel" → {ID}
        var seen = Set<String>()
        var ids: [String] = []
        for key in keys {
            let parts = key.split(separator: ".")
            guard parts.count >= 3 else { continue }
            let eid = String(parts[1])
            if !seen.contains(eid) {
                seen.insert(eid)
                ids.append(eid)
            }
        }

        return ids.compactMap { load(id: $0) }
            .sorted { ($0.deadline ?? .distantFuture) > ($1.deadline ?? .distantFuture) }
    }

    // MARK: - Display

    var displayTitle: String {
        if !kunde.isEmpty {
            return "\(titel) — \(kunde)"
        }
        return titel
    }
}
