//
//  FoodFraudStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Food Fraud Bewertung (B.2)
//  Alles durch TheBrain — kein SwiftData.
//
//  Key-Schema:
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.WIRTSCHAFTSDRUCK    // 1-5
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.HISTORISCH           // 1-5
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.LIEFERKETTE          // 1-5
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.GEOGRAFIE            // 1-5
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.PREISANOMALIE        // 1-5
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.RISIKO_GESAMT        // 5-25
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.RISIKO_LEVEL         // Niedrig/Mittel/Hoch/Kritisch
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.MASSNAHMEN
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.BEWERTER
//  ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.NOTIZEN
//

import Foundation
import Observation

// MARK: - Data Struct

struct FoodFraudData: Identifiable {
    var id: String { "\(lieferantId).\(datum)" }
    let lieferantId: String
    let lieferantName: String
    let datum: String
    var wirtschaftsdruck: Int       // 1-5
    var historisch: Int             // 1-5
    var lieferkette: Int            // 1-5
    var geografie: Int              // 1-5
    var preisanomalie: Int          // 1-5
    var massnahmen: String
    var bewerter: String
    var notizen: String

    var risikoGesamt: Int {
        wirtschaftsdruck + historisch + lieferkette + geografie + preisanomalie
    }

    var risikoLevel: String {
        switch risikoGesamt {
        case 0..<10: return "Niedrig"
        case 10..<15: return "Mittel"
        case 15..<20: return "Hoch"
        default: return "Kritisch"
        }
    }
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class FoodFraudStore {
    private let brain = TheBrain.shared

    var assessments: [FoodFraudData] = []

    // MARK: - Read

    func refresh() {
        // Alle Food-Fraud Bewertungen finden
        let keys = brain.keys(prefix: "^FOODFRAUD.")
            .filter { $0.hasSuffix(".RISIKO_GESAMT") }

        assessments = keys.compactMap { key -> FoodFraudData? in
            // ^FOODFRAUD.{LIEFERANT_ID}.{DATUM}.RISIKO_GESAMT
            let parts = key.components(separatedBy: ".")
            guard parts.count == 4 else { return nil }
            let liefId = parts[1]
            let datum = parts[2]
            return loadAssessment(lieferantId: liefId, datum: datum)
        }.sorted { $0.datum > $1.datum }
    }

    func loadAssessment(lieferantId: String, datum: String) -> FoodFraudData? {
        let p = "^FOODFRAUD.\(lieferantId).\(datum)"
        guard let _: Int = brain.get("\(p).WIRTSCHAFTSDRUCK") else { return nil }

        let lieferantName: String = brain.get("^LIEFERANT.\(lieferantId).NAME") ?? lieferantId

        return FoodFraudData(
            lieferantId: lieferantId,
            lieferantName: lieferantName,
            datum: datum,
            wirtschaftsdruck: brain.get("\(p).WIRTSCHAFTSDRUCK") ?? 1,
            historisch: brain.get("\(p).HISTORISCH") ?? 1,
            lieferkette: brain.get("\(p).LIEFERKETTE") ?? 1,
            geografie: brain.get("\(p).GEOGRAFIE") ?? 1,
            preisanomalie: brain.get("\(p).PREISANOMALIE") ?? 1,
            massnahmen: brain.get("\(p).MASSNAHMEN") ?? "",
            bewerter: brain.get("\(p).BEWERTER") ?? "",
            notizen: brain.get("\(p).NOTIZEN") ?? ""
        )
    }

    // MARK: - Write

    func addAssessment(lieferantId: String, wirtschaftsdruck: Int, historisch: Int,
                       lieferkette: Int, geografie: Int, preisanomalie: Int,
                       massnahmen: String = "", notizen: String = "") {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let datum = df.string(from: Date())
        let p = "^FOODFRAUD.\(lieferantId).\(datum)"

        brain.set("\(p).WIRTSCHAFTSDRUCK", wirtschaftsdruck)
        brain.set("\(p).HISTORISCH", historisch)
        brain.set("\(p).LIEFERKETTE", lieferkette)
        brain.set("\(p).GEOGRAFIE", geografie)
        brain.set("\(p).PREISANOMALIE", preisanomalie)

        let gesamt = wirtschaftsdruck + historisch + lieferkette + geografie + preisanomalie
        brain.set("\(p).RISIKO_GESAMT", gesamt)

        let level: String
        switch gesamt {
        case 0..<10: level = "Niedrig"
        case 10..<15: level = "Mittel"
        case 15..<20: level = "Hoch"
        default: level = "Kritisch"
        }
        brain.set("\(p).RISIKO_LEVEL", level)

        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"
        brain.set("\(p).BEWERTER", userId)
        if !massnahmen.isEmpty { brain.set("\(p).MASSNAHMEN", massnahmen) }
        if !notizen.isEmpty { brain.set("\(p).NOTIZEN", notizen) }

        brain.auditTrail?.log(
            action: "FOODFRAUD_BEWERTET",
            key: p,
            userId: userId,
            details: "Lieferant \(lieferantId): Risiko \(level) (Score: \(gesamt))",
            actorType: "user",
            objectType: "FoodFraud",
            objectId: lieferantId,
            result: "OK"
        )

        refresh()
    }
}
