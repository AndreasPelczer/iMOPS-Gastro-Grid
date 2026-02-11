//
//  AuftragTemplate.swift
//  test25B
//  Source: test25B (einziges Vorkommen)
//
//  Created by Andreas Pelczer on 15.01.26.
//


import Foundation

/// Vorlagen, die du im Auftrag-Detail per Menü auswählen kannst.
enum AuftragTemplate: String, CaseIterable, Identifiable {
    case setzarbeiten = "Setzarbeiten (MEP + SOP)"
    case spaetzleKantine = "Spätzle Kantine (MEP + SOP)"
    case bulgur = "Bulgur (Rezept-Workflow)"
    case buffetFrankfurter = "Buffet: Frankfurter/Wurst"

    var id: String { rawValue }

    /// Die Schritte (MEP + SOP) als reine Texte.
    var steps: [String] {
        switch self {

        case .setzarbeiten:
            return [
                "MEP: Weg & Station prüfen",
                "MEP: GN-Bleche bereitstellen",
                "MEP: Etiketten / Stift / Klebeband",
                "MEP: Handschuhe / Tücher / Reiniger",
                "SOP: Ware holen (Menge + Charge prüfen)",
                "SOP: Bleche belegen (Raster/Abstände Standard)",
                "SOP: Beschriften (Datum/Uhrzeit/Allergene/Charge)",
                "SOP: In Kühlung zurück (Ziel + Stellplatz)",
                "SOP: Übergabe markieren",
                "SOP: Foto (optional)"
            ]

        case .spaetzleKantine:
            return [
                "MEP: Pfanne/Kipper + Fett/Butter bereitstellen",
                "MEP: GN 1/1 6,5 cm bereitstellen",
                "MEP: Transportwagen prüfen",
                "SOP: Spätzle leicht in Butter anbraten",
                "SOP: Auf GN füllen (ca. 5 cm hoch)",
                "SOP: Temperatur prüfen / dokumentieren",
                "SOP: In Kantine bringen / Übergabe"
            ]

        case .bulgur:
            return [
                "MEP: Zutaten abwiegen (Wasser, Salz, Chili, Koriander, Kreuzkümmel, Brühe)",
                "SOP: Wasser aufsetzen / würzen",
                "SOP: Bulgur einrühren",
                "SOP: 12 Minuten dämpfen",
                "SOP: Anschließend auflockern (!!)",
                "SOP: Gewicht prüfen / Portionieren",
                "SOP: Beschriften / Datum / Charge"
            ]

        case .buffetFrankfurter:
            return [
                "MEP: Partybrötchen bereitstellen",
                "MEP: Senf & Ketchup bereitstellen",
                "SOP: Frankfurter Würstchen vorbereiten",
                "SOP: Warmhalten nach Standard",
                "SOP: Transport / Übergabe"
            ]
        }
    }
}

// MARK: - Custom Templates (Brain-persisted)

/// Eigene Vorlagen die der Benutzer aus bestehenden Checklisten erstellt.
/// Gespeichert in TheBrain unter ^TEMPLATE.{id}.*
@available(iOS 17.0, *)
struct CustomTemplate: Identifiable, Equatable {
    let id: String
    var name: String
    var steps: [String]
    var createdAt: Date

    // MARK: - CRUD

    static func load(id: String) -> CustomTemplate? {
        let brain = TheBrain.shared
        guard let name: String = brain.get("^TEMPLATE.\(id).name"),
              let stepsJSON: String = brain.get("^TEMPLATE.\(id).steps"),
              let data = stepsJSON.data(using: .utf8),
              let steps = try? JSONDecoder().decode([String].self, from: data) else {
            return nil
        }
        let ts: Double = brain.get("^TEMPLATE.\(id).createdAt") ?? Date().timeIntervalSince1970
        return CustomTemplate(id: id, name: name, steps: steps, createdAt: Date(timeIntervalSince1970: ts))
    }

    static func loadAll() -> [CustomTemplate] {
        TheBrain.shared.entityIDs("^TEMPLATE")
            .compactMap { load(id: $0) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func save() {
        let brain = TheBrain.shared
        brain.set("^TEMPLATE.\(id).name", name)
        if let data = try? JSONEncoder().encode(steps),
           let json = String(data: data, encoding: .utf8) {
            brain.set("^TEMPLATE.\(id).steps", json)
        }
        brain.set("^TEMPLATE.\(id).createdAt", createdAt.timeIntervalSince1970)
    }

    @discardableResult
    static func create(name: String, steps: [String]) -> CustomTemplate {
        let tpl = CustomTemplate(
            id: UUID().uuidString,
            name: name,
            steps: steps,
            createdAt: Date()
        )
        tpl.save()
        return tpl
    }

    static func delete(id: String) {
        TheBrain.shared.killTree(prefix: "^TEMPLATE.\(id)")
    }
}
