//
//  KernelProduct.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase A: Kernel-native Product-Repraesentation.
//
//  Liest und schreibt Product-Daten aus/in TheBrain (^PRODUKT.{id}.*).
//  Ersetzt @FetchRequest<CDProduct> + @ObservedObject var product: CDProduct in Views.
//
//  Brain-Key-Schema:
//    ^PRODUKT.{id}.name           = String
//    ^PRODUKT.{id}.beschreibung   = String
//    ^PRODUKT.{id}.kategorie      = String (category)
//    ^PRODUKT.{id}.allergene      = String
//    ^PRODUKT.{id}.zusatzstoffe   = String
//    ^PRODUKT.{id}.algorithmus    = String
//    ^PRODUKT.{id}.kcal           = String
//    ^PRODUKT.{id}.fett           = String
//    ^PRODUKT.{id}.zucker         = String
//    ^PRODUKT.{id}.portionen      = String
//    ^PRODUKT.{id}.stockQuantity  = Double
//    ^PRODUKT.{id}.stockUnit      = String
//    ^PRODUKT.{id}.dataSource     = String
//
//  Zutaten (1:N Beziehung):
//    ^ZUTAT.{productID}.{index}.name    = String
//    ^ZUTAT.{productID}.{index}.menge   = String
//    ^ZUTAT.{productID}.{index}.einheit = String
//

import Foundation

@available(iOS 17.0, *)
struct KernelIngredient: Identifiable {
    let id: String          // productID.index
    let productID: String
    let name: String
    let menge: String
    let einheit: String

    static func loadForProduct(productID: String) -> [KernelIngredient] {
        let brain = TheBrain.shared
        let prefix = "^ZUTAT.\(productID)."
        let allKeys = brain.keys(prefix: prefix)

        // Extrahiere unique indices
        var indices = Set<String>()
        for key in allKeys {
            let parts = key.components(separatedBy: ".")
            // ^ZUTAT.productID.index.field → parts[2] = index
            if parts.count >= 4 {
                indices.insert(parts[2])
            }
        }

        return indices.sorted().compactMap { idx -> KernelIngredient? in
            let p = "\(prefix)\(idx)"
            guard let name: String = brain.get("\(p).name"), !name.isEmpty else { return nil }
            return KernelIngredient(
                id: "\(productID).\(idx)",
                productID: productID,
                name: name,
                menge: brain.get("\(p).menge") ?? "",
                einheit: brain.get("\(p).einheit") ?? ""
            )
        }
    }
}

@available(iOS 17.0, *)
struct KernelProduct: Identifiable, Hashable {
    let id: String
    let name: String
    let beschreibung: String
    let kategorie: String
    let allergene: String
    let zusatzstoffe: String
    let algorithmusText: String
    let kcal: String
    let fett: String
    let zucker: String
    let portionen: String
    let stockQuantity: Double
    let stockUnit: String
    let dataSource: String

    // Hashable: nur id vergleichen
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: KernelProduct, rhs: KernelProduct) -> Bool { lhs.id == rhs.id }

    // MARK: - Load from Brain

    static func load(id: String) -> KernelProduct? {
        let brain = TheBrain.shared
        guard let name: String = brain.get("^PRODUKT.\(id).name"), !name.isEmpty else { return nil }

        return KernelProduct(
            id: id,
            name: name,
            beschreibung: brain.get("^PRODUKT.\(id).beschreibung") ?? "",
            kategorie: brain.get("^PRODUKT.\(id).kategorie") ?? "",
            allergene: brain.get("^PRODUKT.\(id).allergene") ?? "",
            zusatzstoffe: brain.get("^PRODUKT.\(id).zusatzstoffe") ?? "",
            algorithmusText: brain.get("^PRODUKT.\(id).algorithmus") ?? "",
            kcal: brain.get("^PRODUKT.\(id).kcal") ?? "",
            fett: brain.get("^PRODUKT.\(id).fett") ?? "",
            zucker: brain.get("^PRODUKT.\(id).zucker") ?? "",
            portionen: brain.get("^PRODUKT.\(id).portionen") ?? "",
            stockQuantity: brain.get("^PRODUKT.\(id).stockQuantity") ?? 0.0,
            stockUnit: brain.get("^PRODUKT.\(id).stockUnit") ?? "Stk.",
            dataSource: brain.get("^PRODUKT.\(id).dataSource") ?? ""
        )
    }

    /// Alle Produkte laden.
    static func loadAll() -> [KernelProduct] {
        TheBrain.shared.entityIDs("^PRODUKT").compactMap { load(id: $0) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Produkte mit Suche und Kategorie-Filter.
    static func search(text: String, category: String) -> [KernelProduct] {
        var results = loadAll()

        if category != "Alle" {
            results = results.filter { $0.kategorie == category }
        }

        let q = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            results = results.filter {
                $0.name.lowercased().contains(q) ||
                $0.kategorie.lowercased().contains(q) ||
                $0.dataSource.lowercased().contains(q)
            }
        }

        return results
    }

    /// Produkte nach IDs laden (fuer gepinnte Produkte).
    static func loadByIDs(_ ids: [String]) -> [String: KernelProduct] {
        var map: [String: KernelProduct] = [:]
        for id in ids {
            if let product = load(id: id) {
                map[id] = product
            }
        }
        return map
    }

    /// Zutaten dieses Produkts.
    var ingredients: [KernelIngredient] {
        KernelIngredient.loadForProduct(productID: id)
    }

    // MARK: - Save / Update

    func save() {
        let brain = TheBrain.shared
        brain.set("^PRODUKT.\(id).name", name)
        brain.set("^PRODUKT.\(id).beschreibung", beschreibung)
        brain.set("^PRODUKT.\(id).kategorie", kategorie)
        brain.set("^PRODUKT.\(id).allergene", allergene)
        brain.set("^PRODUKT.\(id).zusatzstoffe", zusatzstoffe)
        brain.set("^PRODUKT.\(id).algorithmus", algorithmusText)
        brain.set("^PRODUKT.\(id).kcal", kcal)
        brain.set("^PRODUKT.\(id).fett", fett)
        brain.set("^PRODUKT.\(id).zucker", zucker)
        brain.set("^PRODUKT.\(id).portionen", portionen)
        brain.set("^PRODUKT.\(id).stockQuantity", stockQuantity)
        brain.set("^PRODUKT.\(id).stockUnit", stockUnit)
        brain.set("^PRODUKT.\(id).dataSource", dataSource)
    }

    static func updateField(id: String, field: String, value: Any) {
        TheBrain.shared.set("^PRODUKT.\(id).\(field)", value)
    }

    static func delete(id: String) {
        TheBrain.shared.killTree(prefix: "^PRODUKT.\(id)")
        TheBrain.shared.killTree(prefix: "^ZUTAT.\(id)")
    }

    /// Alle eindeutigen Kategorien.
    static func categories() -> [String] {
        var set = Set<String>()
        for product in loadAll() {
            if !product.kategorie.isEmpty { set.insert(product.kategorie) }
        }
        return Array(set).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    // MARK: - Display Helpers

    var hasSafetyInfo: Bool {
        !allergene.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !zusatzstoffe.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var hasNutrition: Bool {
        !kcal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !fett.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !zucker.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
