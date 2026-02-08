//
//  FoodDefenceStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Food Defence Checkliste (B.1)
//  Alles durch TheBrain — kein SwiftData.
//
//  Key-Schema:
//  ^FOODDEFENCE.{DATUM}.PRUEFER
//  ^FOODDEFENCE.{DATUM}.ITEM.{INDEX}.KATEGORIE
//  ^FOODDEFENCE.{DATUM}.ITEM.{INDEX}.FRAGE
//  ^FOODDEFENCE.{DATUM}.ITEM.{INDEX}.ANTWORT    // "ja", "nein", "n/a"
//  ^FOODDEFENCE.{DATUM}.ITEM.{INDEX}.NOTIZEN
//  ^FOODDEFENCE.{DATUM}.SCORE                    // 0-100
//  ^FOODDEFENCE.{DATUM}.NOTIZEN
//

import Foundation
import Observation

// MARK: - Data Structs

struct FoodDefenceCheckData: Identifiable {
    var id: String { datum }
    let datum: String
    var pruefer: String
    var items: [FoodDefenceItemData]
    var score: Double
    var notizen: String
}

struct FoodDefenceItemData: Identifiable {
    var id: Int { index }
    let index: Int
    let kategorie: String
    let frage: String
    var antwort: String             // "ja", "nein", "n/a", ""
    var notizen: String
}

// MARK: - Default Checklist

let foodDefenceDefaultItems: [(kategorie: String, frage: String)] = [
    ("Zugang", "Zugang zu Produktionsbereichen kontrolliert?"),
    ("Zugang", "Besucherprotokoll geführt?"),
    ("Zugang", "Unbefugte Zugänge gesichert?"),
    ("Personal", "Mitarbeiterausweise sichtbar getragen?"),
    ("Personal", "Neue Mitarbeiter überprüft?"),
    ("Personal", "Schulung Food Defence durchgeführt?"),
    ("Lieferung", "Lieferanten identifiziert vor Annahme?"),
    ("Lieferung", "Verplombte Lieferungen auf Integrität geprüft?"),
    ("Lager", "Lager während Nichtbetrieb gesichert?"),
    ("Lager", "Chemikalien separat und verschlossen?"),
    ("IT", "Rezepturen/Produktionsdaten geschützt?"),
    ("IT", "Zugangsdaten regelmäßig geändert?"),
]

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class FoodDefenceStore {
    private let brain = TheBrain.shared

    var checks: [FoodDefenceCheckData] = []

    // MARK: - Read

    func refresh() {
        let keys = brain.keys(prefix: "^FOODDEFENCE.")
            .filter { $0.hasSuffix(".PRUEFER") }

        checks = keys.compactMap { key -> FoodDefenceCheckData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 3 else { return nil }
            let datum = parts[1]
            return loadCheck(datum: datum)
        }.sorted { $0.datum > $1.datum }
    }

    func loadCheck(datum: String) -> FoodDefenceCheckData? {
        let p = "^FOODDEFENCE.\(datum)"
        guard let pruefer: String = brain.get("\(p).PRUEFER") else { return nil }

        var items: [FoodDefenceItemData] = []
        for i in 0..<20 {
            let ip = "\(p).ITEM.\(i)"
            guard let frage: String = brain.get("\(ip).FRAGE") else { break }
            items.append(FoodDefenceItemData(
                index: i,
                kategorie: brain.get("\(ip).KATEGORIE") ?? "",
                frage: frage,
                antwort: brain.get("\(ip).ANTWORT") ?? "",
                notizen: brain.get("\(ip).NOTIZEN") ?? ""
            ))
        }

        return FoodDefenceCheckData(
            datum: datum,
            pruefer: pruefer,
            items: items,
            score: brain.get("\(p).SCORE") ?? 0,
            notizen: brain.get("\(p).NOTIZEN") ?? ""
        )
    }

    // MARK: - Write

    func startCheck() -> String {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let datum = df.string(from: Date())
        let p = "^FOODDEFENCE.\(datum)"
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).PRUEFER", userId)

        // Default-Items eintragen
        for (i, item) in foodDefenceDefaultItems.enumerated() {
            brain.set("\(p).ITEM.\(i).KATEGORIE", item.kategorie)
            brain.set("\(p).ITEM.\(i).FRAGE", item.frage)
            brain.set("\(p).ITEM.\(i).ANTWORT", "")
        }

        brain.auditTrail?.log(
            action: "FOODDEFENCE_GESTARTET",
            key: p,
            userId: userId,
            details: "Food Defence Checkliste gestartet",
            actorType: "user",
            objectType: "FoodDefence",
            result: "OK"
        )

        refresh()
        return datum
    }

    func answerItem(datum: String, index: Int, antwort: String, notizen: String = "") {
        let p = "^FOODDEFENCE.\(datum).ITEM.\(index)"
        brain.set("\(p).ANTWORT", antwort)
        if !notizen.isEmpty { brain.set("\(p).NOTIZEN", notizen) }
        recalculateScore(datum: datum)
        refresh()
    }

    private func recalculateScore(datum: String) {
        let p = "^FOODDEFENCE.\(datum)"
        var total = 0
        var answered = 0

        for i in 0..<20 {
            guard let _: String = brain.get("\(p).ITEM.\(i).FRAGE") else { break }
            let antwort: String = brain.get("\(p).ITEM.\(i).ANTWORT") ?? ""
            if antwort == "ja" { total += 1; answered += 1 }
            else if antwort == "nein" { answered += 1 }
            else if antwort == "n/a" { /* ignoriert */ }
        }

        let score = answered > 0 ? Double(total) / Double(answered) * 100.0 : 0
        brain.set("\(p).SCORE", score)
    }

    func completeCheck(datum: String, notizen: String = "") {
        let p = "^FOODDEFENCE.\(datum)"
        if !notizen.isEmpty { brain.set("\(p).NOTIZEN", notizen) }

        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"
        let score: Double = brain.get("\(p).SCORE") ?? 0

        brain.auditTrail?.log(
            action: "FOODDEFENCE_ABGESCHLOSSEN",
            key: p,
            userId: userId,
            details: "Score: \(String(format: "%.0f", score))%",
            actorType: "user",
            objectType: "FoodDefence",
            result: "OK"
        )
    }
}
