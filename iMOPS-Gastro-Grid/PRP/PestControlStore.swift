//
//  PestControlStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Schädlingsbekämpfung (A.2)
//  Alles durch TheBrain — kein SwiftData.
//
//  Key-Schema:
//  ^SCHAEDLING.STATION.{ID}.NR           // "K01", "K02"
//  ^SCHAEDLING.STATION.{ID}.ORT          // "Küche Eingang"
//  ^SCHAEDLING.STATION.{ID}.TYP          // "Köderbox", "Falle", "UV-Lampe"
//  ^SCHAEDLING.STATION.{ID}.INSTALLIERT  // ISO-Datum
//  ^SCHAEDLING.STATION.{ID}.INTERVALL    // Tage zwischen Kontrollen
//  ^SCHAEDLING.STATION.{ID}.AKTIV        // "true"/"false"
//  ^SCHAEDLING.STATION.{ID}.LETZTE_KONTROLLE  // ISO-Datum
//
//  ^SCHAEDLING.KONTROLLE.{DATUM}.{STATION_ID}.PRUEFER   // User-ID
//  ^SCHAEDLING.KONTROLLE.{DATUM}.{STATION_ID}.BEFUND    // "Keine", "Köder angenommen", "Befall"
//  ^SCHAEDLING.KONTROLLE.{DATUM}.{STATION_ID}.MASSNAHME
//  ^SCHAEDLING.KONTROLLE.{DATUM}.{STATION_ID}.GEMELDET  // "true"/"false"
//  ^SCHAEDLING.KONTROLLE.{DATUM}.{STATION_ID}.NOTIZEN
//

import Foundation
import Observation

// MARK: - Data Structs

struct PestStationData: Identifiable {
    let id: String
    var nr: String                  // "K01"
    var ort: String
    var typ: String
    var installiert: String         // ISO-Datum
    var intervall: Int              // Tage
    var aktiv: Bool
    var letzteKontrolle: String     // ISO-Datum

    var istFaellig: Bool {
        guard !letzteKontrolle.isEmpty else { return true }
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        guard let letzte = df.date(from: letzteKontrolle) else { return true }
        let tage = Calendar.current.dateComponents([.day], from: letzte, to: Date()).day ?? 0
        return tage >= intervall
    }
}

struct PestCheckData: Identifiable {
    var id: String { "\(datum).\(stationId)" }
    let datum: String
    let stationId: String
    var pruefer: String
    var befund: String
    var massnahme: String
    var gemeldet: Bool
    var notizen: String
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class PestControlStore {
    private let brain = TheBrain.shared

    var stations: [PestStationData] = []
    var recentChecks: [PestCheckData] = []

    // MARK: - Read

    func refresh() {
        loadStations()
        loadRecentChecks()
    }

    private func loadStations() {
        let keys = brain.keys(prefix: "^SCHAEDLING.STATION.")
            .filter { $0.hasSuffix(".NR") }

        stations = keys.compactMap { key -> PestStationData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 4 else { return nil }
            let id = parts[2]
            let p = "^SCHAEDLING.STATION.\(id)"

            guard let nr: String = brain.get("\(p).NR") else { return nil }

            return PestStationData(
                id: id,
                nr: nr,
                ort: brain.get("\(p).ORT") ?? "",
                typ: brain.get("\(p).TYP") ?? "",
                installiert: brain.get("\(p).INSTALLIERT") ?? "",
                intervall: brain.get("\(p).INTERVALL") ?? 30,
                aktiv: (brain.get("\(p).AKTIV") as String?) != "false",
                letzteKontrolle: brain.get("\(p).LETZTE_KONTROLLE") ?? ""
            )
        }.sorted { $0.nr < $1.nr }
    }

    private func loadRecentChecks() {
        let keys = brain.keys(prefix: "^SCHAEDLING.KONTROLLE.")
            .filter { $0.hasSuffix(".PRUEFER") }

        recentChecks = keys.compactMap { key -> PestCheckData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 5 else { return nil }
            let datum = parts[2]
            let stationId = parts[3]
            let p = "^SCHAEDLING.KONTROLLE.\(datum).\(stationId)"

            return PestCheckData(
                datum: datum,
                stationId: stationId,
                pruefer: brain.get("\(p).PRUEFER") ?? "",
                befund: brain.get("\(p).BEFUND") ?? "",
                massnahme: brain.get("\(p).MASSNAHME") ?? "",
                gemeldet: (brain.get("\(p).GEMELDET") as String?) == "true",
                notizen: brain.get("\(p).NOTIZEN") ?? ""
            )
        }.sorted { $0.datum > $1.datum }

        if recentChecks.count > 20 {
            recentChecks = Array(recentChecks.prefix(20))
        }
    }

    var dueStations: [PestStationData] {
        stations.filter { $0.aktiv && $0.istFaellig }
    }

    // MARK: - Write

    func addStation(nr: String, ort: String, typ: String, intervall: Int = 30) {
        let id = UUID().uuidString.prefix(8).uppercased()
        let p = "^SCHAEDLING.STATION.\(id)"
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]

        brain.set("\(p).NR", nr)
        brain.set("\(p).ORT", ort)
        brain.set("\(p).TYP", typ)
        brain.set("\(p).INTERVALL", intervall)
        brain.set("\(p).INSTALLIERT", df.string(from: Date()))
        brain.set("\(p).AKTIV", "true")

        brain.auditTrail?.log(
            action: "SCHAEDLING_STATION_ERSTELLT",
            key: p,
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "Station \(nr) (\(typ)) bei \(ort)",
            actorType: "user",
            objectType: "Schädlingsstation",
            objectId: String(id),
            result: "OK"
        )

        refresh()
    }

    func recordCheck(stationId: String, befund: String, massnahme: String = "",
                     gemeldet: Bool = false, notizen: String = "") {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let datum = df.string(from: Date())
        let p = "^SCHAEDLING.KONTROLLE.\(datum).\(stationId)"
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).PRUEFER", userId)
        brain.set("\(p).BEFUND", befund)
        if !massnahme.isEmpty { brain.set("\(p).MASSNAHME", massnahme) }
        if gemeldet { brain.set("\(p).GEMELDET", "true") }
        if !notizen.isEmpty { brain.set("\(p).NOTIZEN", notizen) }

        // Letzte Kontrolle auf Station aktualisieren
        brain.set("^SCHAEDLING.STATION.\(stationId).LETZTE_KONTROLLE", datum)

        brain.auditTrail?.log(
            action: "SCHAEDLING_KONTROLLE",
            key: p,
            userId: userId,
            details: "Station \(stationId): \(befund)\(gemeldet ? " [GEMELDET]" : "")",
            actorType: "user",
            objectType: "Schädlingskontrolle",
            objectId: stationId,
            result: "OK"
        )

        refresh()
    }
}
