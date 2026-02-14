//
//  TemperatureStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4 Backlog: Temperatur-Erfassung (CCP-01 / CCP-02)
//  Alles durch TheBrain — kein SwiftData.
//  Nutzt KernelValidator.validateTemperature / validateCoreTemperature.
//
//  Key-Schema:
//  ^TEMPERATUR.{DATUM}.{ID}.ORT           // "Kühlraum 1", "Tiefkühler", "Herd 3"
//  ^TEMPERATUR.{DATUM}.{ID}.TYP           // "kuehlung" oder "kern"
//  ^TEMPERATUR.{DATUM}.{ID}.WERT          // Grad Celsius
//  ^TEMPERATUR.{DATUM}.{ID}.GRENZWERT     // Max (Kühlung) oder Min (Kern)
//  ^TEMPERATUR.{DATUM}.{ID}.OK            // "true"/"false"
//  ^TEMPERATUR.{DATUM}.{ID}.ZEIT          // ISO-Timestamp
//  ^TEMPERATUR.{DATUM}.{ID}.GEMESSEN_VON  // User-ID
//  ^TEMPERATUR.{DATUM}.{ID}.MASSNAHME     // Bei Abweichung
//

import Foundation
import Observation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Temperature")

// MARK: - Data Struct

struct TemperatureReading: Identifiable {
    let id: String
    let datum: String
    var ort: String
    var typ: String                 // "kuehlung" oder "kern"
    var wert: Double
    var grenzwert: Double
    var ok: Bool
    var zeit: String
    var gemessenVon: String
    var massnahme: String

    var typLabel: String {
        typ == "kern" ? "Kerntemperatur" : "Kühlung"
    }
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class TemperatureStore {
    private let brain = TheBrain.shared

    var todayReadings: [TemperatureReading] = []
    var recentReadings: [TemperatureReading] = []

    private var todayString: String {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        return df.string(from: Date())
    }

    // MARK: - Read

    func refresh() {
        loadTodayReadings()
        loadRecentReadings()
    }

    private func loadTodayReadings() {
        let today = todayString
        let keys = brain.keys(prefix: "^TEMPERATUR.\(today).")
            .filter { $0.hasSuffix(".ORT") }

        todayReadings = keys.compactMap { key -> TemperatureReading? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 4 else { return nil }
            let id = parts[2]
            return loadReading(datum: today, id: id)
        }.sorted { $0.zeit > $1.zeit }
    }

    private func loadRecentReadings() {
        let keys = brain.keys(prefix: "^TEMPERATUR.")
            .filter { $0.hasSuffix(".ORT") }

        recentReadings = keys.compactMap { key -> TemperatureReading? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 4 else { return nil }
            let datum = parts[1]
            let id = parts[2]
            return loadReading(datum: datum, id: id)
        }.sorted { $0.zeit > $1.zeit }

        if recentReadings.count > 30 {
            recentReadings = Array(recentReadings.prefix(30))
        }
    }

    private func loadReading(datum: String, id: String) -> TemperatureReading? {
        let p = "^TEMPERATUR.\(datum).\(id)"
        guard let ort: String = brain.get("\(p).ORT") else { return nil }

        return TemperatureReading(
            id: id,
            datum: datum,
            ort: ort,
            typ: brain.get("\(p).TYP") ?? "kuehlung",
            wert: brain.get("\(p).WERT") ?? 0,
            grenzwert: brain.get("\(p).GRENZWERT") ?? 7.0,
            ok: (brain.get("\(p).OK") as String?) == "true",
            zeit: brain.get("\(p).ZEIT") ?? "",
            gemessenVon: brain.get("\(p).GEMESSEN_VON") ?? "",
            massnahme: brain.get("\(p).MASSNAHME") ?? ""
        )
    }

    var abweichungenHeute: Int {
        todayReadings.filter { !$0.ok }.count
    }

    /// Anzahl aller Messwerte im Brain (alle Tage).
    var totalReadingCount: Int {
        brain.keys(prefix: "^TEMPERATUR.").filter { $0.hasSuffix(".ORT") }.count
    }

    // MARK: - Retention / Purge

    /// Loescht Temperatur-Messwerte die aelter als `days` Tage sind.
    /// Gibt die Anzahl geloeschter Datensaetze zurueck.
    @discardableResult
    func purgeOldRecords(olderThanDays days: Int = 180) -> Int {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let cutoffString = df.string(from: cutoffDate)

        let allKeys = brain.keys(prefix: "^TEMPERATUR.").filter { $0.hasSuffix(".ORT") }
        var purgedCount = 0

        for key in allKeys {
            let parts = key.components(separatedBy: ".")
            guard parts.count == 4 else { continue }
            let datum = parts[1]

            // ISO8601-Datum-Strings sind lexikographisch vergleichbar
            if datum < cutoffString {
                let id = parts[2]
                brain.killTree(prefix: "^TEMPERATUR.\(datum).\(id)")
                purgedCount += 1
            }
        }

        if purgedCount > 0 {
            logger.info("Retention — \(purgedCount) Messwerte aelter als \(days) Tage geloescht.")
            brain.auditTrail?.log(
                action: "RETENTION_PURGE",
                userId: "SYSTEM",
                details: "\(purgedCount) Temperatur-Messwerte aelter als \(days) Tage geloescht.",
                actorType: "system",
                objectType: "Temperatur",
                result: "OK"
            )
        }

        return purgedCount
    }

    // MARK: - Write

    func recordTemperature(ort: String, typ: String, wert: Double,
                           grenzwert: Double? = nil, massnahme: String = "") {
        let datum = todayString
        let id = UUID().uuidString.prefix(8).uppercased()
        let p = "^TEMPERATUR.\(datum).\(id)"
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"
        let fullDf = ISO8601DateFormatter()

        // Grenzwert: CCP-02 Kühlung default 7°C, CCP-01 Kern default 72°C
        let limit = grenzwert ?? (typ == "kern" ? 72.0 : 7.0)

        // Validierung über KernelValidator
        let isOk: Bool
        if typ == "kern" {
            let result = KernelValidator.validateCoreTemperature(wert, minRequired: limit)
            isOk = (try? result.get()) != nil
        } else {
            let result = KernelValidator.validateTemperature(wert, maxAllowed: limit, context: ort)
            isOk = (try? result.get()) != nil
        }

        brain.set("\(p).ORT", ort)
        brain.set("\(p).TYP", typ)
        brain.set("\(p).WERT", wert)
        brain.set("\(p).GRENZWERT", limit)
        brain.set("\(p).OK", isOk ? "true" : "false")
        brain.set("\(p).ZEIT", fullDf.string(from: Date()))
        brain.set("\(p).GEMESSEN_VON", userId)
        if !massnahme.isEmpty { brain.set("\(p).MASSNAHME", massnahme) }

        let ruleId = typ == "kern" ? "HACCP-CCP-01" : "HACCP-CCP-02"
        brain.auditTrail?.log(
            action: isOk ? "TEMPERATUR_OK" : "TEMPERATUR_ABWEICHUNG",
            key: p,
            userId: userId,
            details: "\(ort): \(String(format: "%.1f", wert))°C (\(typ == "kern" ? "Kern" : "Kühlung"), Grenzwert: \(String(format: "%.1f", limit))°C)",
            actorType: "user",
            objectType: "Temperatur",
            objectId: String(id),
            result: isOk ? "OK" : "FAIL",
            ruleId: ruleId
        )

        refresh()
    }
}
