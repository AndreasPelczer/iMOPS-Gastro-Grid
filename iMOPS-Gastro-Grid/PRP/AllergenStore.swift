//
//  AllergenStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Allergen-Matrix (A.4)
//  Alles durch TheBrain — kein SwiftData.
//
//  Key-Schema:
//  ^ALLERGEN.REZEPT.{ID}.NAME              // Rezeptname
//  ^ALLERGEN.REZEPT.{ID}.ENTHAELT          // "A,G,I" (komma-getrennte Codes)
//  ^ALLERGEN.REZEPT.{ID}.KREUZ             // "D,F" (Kreuzkontamination)
//  ^ALLERGEN.REZEPT.{ID}.AKTUALISIERT      // ISO-Datum
//  ^ALLERGEN.REZEPT.{ID}.AKTUALISIERT_VON  // User-ID
//

import Foundation
import Observation

// MARK: - Data Struct

struct RecipeAllergenData: Identifiable {
    let id: String
    var name: String
    var enthaelt: [String]          // Allergen-Codes ["A", "G", "I"]
    var kreuzkontamination: [String] // Mögliche Kreuzkontamination ["D", "F"]
    var aktualisiert: String
    var aktualisiertVon: String
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class AllergenStore {
    private let brain = TheBrain.shared

    var rezepte: [RecipeAllergenData] = []

    // MARK: - Read

    func refresh() {
        let keys = brain.keys(prefix: "^ALLERGEN.REZEPT.")
            .filter { $0.hasSuffix(".NAME") }

        rezepte = keys.compactMap { key -> RecipeAllergenData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 4 else { return nil }
            let id = parts[2]
            return loadRezept(id: id)
        }.sorted { $0.name < $1.name }
    }

    func loadRezept(id: String) -> RecipeAllergenData? {
        let p = "^ALLERGEN.REZEPT.\(id)"
        guard let name: String = brain.get("\(p).NAME") else { return nil }

        let enthaeltStr: String = brain.get("\(p).ENTHAELT") ?? ""
        let kreuzStr: String = brain.get("\(p).KREUZ") ?? ""

        return RecipeAllergenData(
            id: id,
            name: name,
            enthaelt: enthaeltStr.isEmpty ? [] : enthaeltStr.components(separatedBy: ","),
            kreuzkontamination: kreuzStr.isEmpty ? [] : kreuzStr.components(separatedBy: ","),
            aktualisiert: brain.get("\(p).AKTUALISIERT") ?? "",
            aktualisiertVon: brain.get("\(p).AKTUALISIERT_VON") ?? ""
        )
    }

    // MARK: - Write

    func addRezept(name: String, enthaelt: [String], kreuzkontamination: [String] = []) {
        let id = UUID().uuidString.prefix(8).uppercased()
        saveRezept(id: id, name: name, enthaelt: enthaelt, kreuzkontamination: kreuzkontamination)
    }

    func updateRezept(id: String, name: String, enthaelt: [String], kreuzkontamination: [String]) {
        saveRezept(id: id, name: name, enthaelt: enthaelt, kreuzkontamination: kreuzkontamination)
    }

    private func saveRezept(id: String, name: String, enthaelt: [String], kreuzkontamination: [String]) {
        let p = "^ALLERGEN.REZEPT.\(id)"
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).NAME", name)
        brain.set("\(p).ENTHAELT", enthaelt.joined(separator: ","))
        brain.set("\(p).KREUZ", kreuzkontamination.joined(separator: ","))
        brain.set("\(p).AKTUALISIERT", df.string(from: Date()))
        brain.set("\(p).AKTUALISIERT_VON", userId)

        brain.auditTrail?.log(
            action: "ALLERGEN_AKTUALISIERT",
            key: p,
            userId: userId,
            details: "Rezept '\(name)': \(enthaelt.joined(separator: ","))",
            actorType: "user",
            objectType: "Allergen",
            objectId: id,
            result: "OK"
        )

        refresh()
    }
}
