//
//  RecallStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Rückruf-Simulation (A.5)
//  Alles durch TheBrain — kein SwiftData.
//
//  Key-Schema:
//  ^RUECKRUF.{ID}.DATUM                   // ISO-Datum
//  ^RUECKRUF.{ID}.LEITER                  // User-ID
//  ^RUECKRUF.{ID}.SZENARIO                // "Salmonellen in Charge X"
//  ^RUECKRUF.{ID}.PRODUKT
//  ^RUECKRUF.{ID}.CHARGE
//  ^RUECKRUF.{ID}.START                   // ISO-Timestamp
//  ^RUECKRUF.{ID}.IDENTIFIZIERT           // ISO-Timestamp (Charge identifiziert)
//  ^RUECKRUF.{ID}.KONTAKTIERT             // ISO-Timestamp (Kunden kontaktiert)
//  ^RUECKRUF.{ID}.ABGESCHLOSSEN           // ISO-Timestamp
//  ^RUECKRUF.{ID}.KUNDEN_IDENTIFIZIERT    // Anzahl
//  ^RUECKRUF.{ID}.KUNDEN_KONTAKTIERT      // Anzahl
//  ^RUECKRUF.{ID}.WARE_ZURUECK_PROZENT    // 0-100
//  ^RUECKRUF.{ID}.ZIEL_ERREICHT           // "true"/"false" (< 4h)
//  ^RUECKRUF.{ID}.NOTIZEN
//  ^RUECKRUF.{ID}.LESSONS_LEARNED
//

import Foundation
import Observation

// MARK: - Data Struct

struct RecallData: Identifiable {
    let id: String
    var datum: String
    var leiter: String
    var szenario: String
    var produkt: String
    var charge: String
    var start: String               // ISO-Timestamp
    var identifiziert: String
    var kontaktiert: String
    var abgeschlossen: String
    var kundenIdentifiziert: Int
    var kundenKontaktiert: Int
    var wareZurueckProzent: Double
    var zielErreicht: Bool          // IFS: < 4h
    var notizen: String
    var lessonsLearned: String

    var dauerMinuten: Int? {
        let df = ISO8601DateFormatter()
        guard let s = df.date(from: start),
              let e = df.date(from: abgeschlossen) else { return nil }
        return Int(e.timeIntervalSince(s) / 60)
    }
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class RecallStore {
    private let brain = TheBrain.shared

    var simulations: [RecallData] = []

    // MARK: - Read

    func refresh() {
        let keys = brain.keys(prefix: "^RUECKRUF.")
            .filter { $0.hasSuffix(".DATUM") }

        simulations = keys.compactMap { key -> RecallData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 3 else { return nil }
            let id = parts[1]
            return loadSimulation(id: id)
        }.sorted { $0.datum > $1.datum }
    }

    func loadSimulation(id: String) -> RecallData? {
        let p = "^RUECKRUF.\(id)"
        guard let datum: String = brain.get("\(p).DATUM") else { return nil }

        return RecallData(
            id: id,
            datum: datum,
            leiter: brain.get("\(p).LEITER") ?? "",
            szenario: brain.get("\(p).SZENARIO") ?? "",
            produkt: brain.get("\(p).PRODUKT") ?? "",
            charge: brain.get("\(p).CHARGE") ?? "",
            start: brain.get("\(p).START") ?? "",
            identifiziert: brain.get("\(p).IDENTIFIZIERT") ?? "",
            kontaktiert: brain.get("\(p).KONTAKTIERT") ?? "",
            abgeschlossen: brain.get("\(p).ABGESCHLOSSEN") ?? "",
            kundenIdentifiziert: brain.get("\(p).KUNDEN_IDENTIFIZIERT") ?? 0,
            kundenKontaktiert: brain.get("\(p).KUNDEN_KONTAKTIERT") ?? 0,
            wareZurueckProzent: brain.get("\(p).WARE_ZURUECK_PROZENT") ?? 0,
            zielErreicht: (brain.get("\(p).ZIEL_ERREICHT") as String?) == "true",
            notizen: brain.get("\(p).NOTIZEN") ?? "",
            lessonsLearned: brain.get("\(p).LESSONS_LEARNED") ?? ""
        )
    }

    // MARK: - Write

    func startSimulation(szenario: String, produkt: String, charge: String = "") -> String {
        let id = UUID().uuidString.prefix(8).uppercased()
        let p = "^RUECKRUF.\(id)"
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let fullDf = ISO8601DateFormatter()
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).DATUM", df.string(from: Date()))
        brain.set("\(p).LEITER", userId)
        brain.set("\(p).SZENARIO", szenario)
        brain.set("\(p).PRODUKT", produkt)
        if !charge.isEmpty { brain.set("\(p).CHARGE", charge) }
        brain.set("\(p).START", fullDf.string(from: Date()))

        brain.auditTrail?.log(
            action: "RUECKRUF_GESTARTET",
            key: p,
            userId: userId,
            details: "Simulation: \(szenario)",
            actorType: "user",
            objectType: "Rückruf",
            objectId: String(id),
            result: "OK"
        )

        refresh()
        return String(id)
    }

    func markIdentified(simulationId: String) {
        let fullDf = ISO8601DateFormatter()
        brain.set("^RUECKRUF.\(simulationId).IDENTIFIZIERT", fullDf.string(from: Date()))
        refresh()
    }

    func markContacted(simulationId: String, kundenIdentifiziert: Int, kundenKontaktiert: Int) {
        let fullDf = ISO8601DateFormatter()
        let p = "^RUECKRUF.\(simulationId)"
        brain.set("\(p).KONTAKTIERT", fullDf.string(from: Date()))
        brain.set("\(p).KUNDEN_IDENTIFIZIERT", kundenIdentifiziert)
        brain.set("\(p).KUNDEN_KONTAKTIERT", kundenKontaktiert)
        refresh()
    }

    func completeSimulation(simulationId: String, wareZurueckProzent: Double,
                            notizen: String = "", lessonsLearned: String = "") {
        let fullDf = ISO8601DateFormatter()
        let p = "^RUECKRUF.\(simulationId)"
        let endTime = fullDf.string(from: Date())
        brain.set("\(p).ABGESCHLOSSEN", endTime)
        brain.set("\(p).WARE_ZURUECK_PROZENT", wareZurueckProzent)

        // IFS: Rückruf innerhalb 4h
        if let startStr: String = brain.get("\(p).START"),
           let start = fullDf.date(from: startStr) {
            let dauer = Date().timeIntervalSince(start)
            brain.set("\(p).ZIEL_ERREICHT", dauer <= 4 * 3600 ? "true" : "false")
        }

        if !notizen.isEmpty { brain.set("\(p).NOTIZEN", notizen) }
        if !lessonsLearned.isEmpty { brain.set("\(p).LESSONS_LEARNED", lessonsLearned) }

        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"
        brain.auditTrail?.log(
            action: "RUECKRUF_ABGESCHLOSSEN",
            key: p,
            userId: userId,
            details: "Simulation abgeschlossen",
            actorType: "user",
            objectType: "Rückruf",
            objectId: simulationId,
            result: "OK"
        )

        refresh()
    }
}
