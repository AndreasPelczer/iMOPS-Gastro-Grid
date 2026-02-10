//
//  KernelLexikonEntry.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase A: Kernel-native Lexikon-Repraesentation.
//
//  Liest und schreibt Lexikon-Daten aus/in TheBrain (^LEXIKON.{id}.*).
//  Ersetzt @FetchRequest<CDLexikonEntry> + @ObservedObject in Views.
//
//  Brain-Key-Schema:
//    ^LEXIKON.{id}.name         = String
//    ^LEXIKON.{id}.code         = String
//    ^LEXIKON.{id}.kategorie    = String
//    ^LEXIKON.{id}.beschreibung = String
//    ^LEXIKON.{id}.details      = String
//

import Foundation

@available(iOS 17.0, *)
struct KernelLexikonEntry: Identifiable, Hashable {
    let id: String
    let name: String
    let code: String
    let kategorie: String
    let beschreibung: String
    let details: String

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: KernelLexikonEntry, rhs: KernelLexikonEntry) -> Bool { lhs.id == rhs.id }

    // MARK: - Load from Brain

    static func load(id: String) -> KernelLexikonEntry? {
        let brain = TheBrain.shared
        guard let name: String = brain.get("^LEXIKON.\(id).name"), !name.isEmpty else { return nil }

        return KernelLexikonEntry(
            id: id,
            name: name,
            code: brain.get("^LEXIKON.\(id).code") ?? "",
            kategorie: brain.get("^LEXIKON.\(id).kategorie") ?? "",
            beschreibung: brain.get("^LEXIKON.\(id).beschreibung") ?? "",
            details: brain.get("^LEXIKON.\(id).details") ?? ""
        )
    }

    /// Alle Lexikon-Eintraege laden.
    static func loadAll() -> [KernelLexikonEntry] {
        TheBrain.shared.entityIDs("^LEXIKON").compactMap { load(id: $0) }
            .sorted {
                if $0.kategorie != $1.kategorie {
                    return $0.kategorie.localizedCaseInsensitiveCompare($1.kategorie) == .orderedAscending
                }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
    }

    /// Lexikon-Eintraege mit Suche und Kategorie-Filter.
    static func search(text: String, category: String) -> [KernelLexikonEntry] {
        var results = loadAll()

        if category != "Alle" {
            results = results.filter { $0.kategorie == category }
        }

        let q = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            results = results.filter {
                $0.name.lowercased().contains(q) ||
                $0.code.lowercased().contains(q) ||
                $0.kategorie.lowercased().contains(q) ||
                $0.beschreibung.lowercased().contains(q)
            }
        }

        return results
    }

    /// Lexikon-Eintraege nach Codes laden (fuer gepinnte Eintraege).
    static func loadByCodes(_ codes: [String]) -> [String: KernelLexikonEntry] {
        let all = loadAll()
        var map: [String: KernelLexikonEntry] = [:]
        for entry in all where codes.contains(entry.code) {
            map[entry.code] = entry
        }
        return map
    }

    // MARK: - Save / Update

    func save() {
        let brain = TheBrain.shared
        brain.set("^LEXIKON.\(id).name", name)
        brain.set("^LEXIKON.\(id).code", code)
        brain.set("^LEXIKON.\(id).kategorie", kategorie)
        brain.set("^LEXIKON.\(id).beschreibung", beschreibung)
        brain.set("^LEXIKON.\(id).details", details)
    }

    static func update(id: String, name: String? = nil, beschreibung: String? = nil, details: String? = nil) {
        let brain = TheBrain.shared
        if let v = name { brain.set("^LEXIKON.\(id).name", v) }
        if let v = beschreibung { brain.set("^LEXIKON.\(id).beschreibung", v) }
        if let v = details { brain.set("^LEXIKON.\(id).details", v) }
    }

    static func delete(id: String) {
        TheBrain.shared.killTree(prefix: "^LEXIKON.\(id)")
    }

    /// Alle eindeutigen Kategorien.
    static func categories() -> [String] {
        var set = Set<String>()
        for entry in loadAll() {
            if !entry.kategorie.isEmpty { set.insert(entry.kategorie) }
        }
        return Array(set).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }
}
