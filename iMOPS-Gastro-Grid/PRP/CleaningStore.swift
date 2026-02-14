//
//  CleaningStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Reinigung & Desinfektion (A.1)
//  Alles durch TheBrain — kein SwiftData.
//
//  Key-Schema:
//  ^REINIGUNG.PLAN.{BEREICH}.FREQUENZ          // "daily", "weekly", "monthly"
//  ^REINIGUNG.PLAN.{BEREICH}.ZUSTAENDIG        // User-ID
//  ^REINIGUNG.PLAN.{BEREICH}.SOP               // z.B. "SOP-CLEAN-01"
//  ^REINIGUNG.PLAN.{BEREICH}.AKTIV             // "true"/"false"
//
//  ^REINIGUNG.RECORD.{DATUM}.{BEREICH}.VON     // User-ID (Durchführer)
//  ^REINIGUNG.RECORD.{DATUM}.{BEREICH}.METHODE // "Wischen", "Desinfektion", "Grundreinigung"
//  ^REINIGUNG.RECORD.{DATUM}.{BEREICH}.MITTEL  // Verwendete Chemikalien
//  ^REINIGUNG.RECORD.{DATUM}.{BEREICH}.GEPRUEFT       // "true"/"false"
//  ^REINIGUNG.RECORD.{DATUM}.{BEREICH}.PRUEFER        // User-ID (4-Augen)
//  ^REINIGUNG.RECORD.{DATUM}.{BEREICH}.PRUEFZEIT      // ISO-Timestamp
//  ^REINIGUNG.RECORD.{DATUM}.{BEREICH}.NOTIZEN
//

import Foundation
import Observation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Cleaning")

// MARK: - Data Structs

struct CleaningScheduleData: Identifiable {
    var id: String { bereich }
    let bereich: String
    var frequenz: String            // "daily", "weekly", "monthly"
    var zustaendig: String
    var sopReference: String
    var aktiv: Bool
}

struct CleaningRecordData: Identifiable {
    var id: String { "\(datum).\(bereich)" }
    let datum: String
    let bereich: String
    var von: String                 // Durchführer
    var methode: String
    var mittel: String
    var geprueft: Bool              // 4-Augen-Prinzip
    var pruefer: String
    var pruefzeit: String
    var notizen: String
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class CleaningStore {
    private let brain = TheBrain.shared

    var schedules: [CleaningScheduleData] = []
    var todayRecords: [CleaningRecordData] = []
    var recentRecords: [CleaningRecordData] = []

    private var todayString: String {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        return df.string(from: Date())
    }

    // MARK: - Read

    func refresh() {
        loadSchedules()
        loadTodayRecords()
        loadRecentRecords()
    }

    private func loadSchedules() {
        let keys = brain.keys(prefix: "^REINIGUNG.PLAN.")
            .filter { $0.hasSuffix(".FREQUENZ") }

        schedules = keys.compactMap { key -> CleaningScheduleData? in
            // ^REINIGUNG.PLAN.{BEREICH}.FREQUENZ
            let parts = key.components(separatedBy: ".")
            guard parts.count == 4 else { return nil }
            let bereich = parts[2]
            let p = "^REINIGUNG.PLAN.\(bereich)"

            return CleaningScheduleData(
                bereich: bereich,
                frequenz: brain.get("\(p).FREQUENZ") ?? "daily",
                zustaendig: brain.get("\(p).ZUSTAENDIG") ?? "",
                sopReference: brain.get("\(p).SOP") ?? "",
                aktiv: (brain.get("\(p).AKTIV") as String?) != "false"
            )
        }
    }

    private func loadTodayRecords() {
        let today = todayString
        let keys = brain.keys(prefix: "^REINIGUNG.RECORD.\(today).")
            .filter { $0.hasSuffix(".VON") }

        todayRecords = keys.compactMap { key -> CleaningRecordData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 5 else { return nil }
            let bereich = parts[3]
            return loadRecord(datum: today, bereich: bereich)
        }
    }

    private func loadRecentRecords() {
        let keys = brain.keys(prefix: "^REINIGUNG.RECORD.")
            .filter { $0.hasSuffix(".VON") }

        recentRecords = keys.compactMap { key -> CleaningRecordData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 5 else { return nil }
            let datum = parts[2]
            let bereich = parts[3]
            return loadRecord(datum: datum, bereich: bereich)
        }.sorted { $0.datum > $1.datum }

        // Max 20 anzeigen
        if recentRecords.count > 20 {
            recentRecords = Array(recentRecords.prefix(20))
        }
    }

    private func loadRecord(datum: String, bereich: String) -> CleaningRecordData? {
        let p = "^REINIGUNG.RECORD.\(datum).\(bereich)"
        guard let von: String = brain.get("\(p).VON") else { return nil }

        return CleaningRecordData(
            datum: datum,
            bereich: bereich,
            von: von,
            methode: brain.get("\(p).METHODE") ?? "",
            mittel: brain.get("\(p).MITTEL") ?? "",
            geprueft: (brain.get("\(p).GEPRUEFT") as String?) == "true",
            pruefer: brain.get("\(p).PRUEFER") ?? "",
            pruefzeit: brain.get("\(p).PRUEFZEIT") ?? "",
            notizen: brain.get("\(p).NOTIZEN") ?? ""
        )
    }

    /// Bereiche die heute fällig aber noch nicht erledigt sind
    var dueToday: [CleaningScheduleData] {
        let activeSchedules = schedules.filter { $0.aktiv }
        let erledigt = Set(todayRecords.map { $0.bereich })

        return activeSchedules.filter { schedule in
            // daily ist immer fällig
            if schedule.frequenz == "daily" { return !erledigt.contains(schedule.bereich) }
            // weekly/monthly: vereinfacht — immer fällig wenn nicht erledigt
            return !erledigt.contains(schedule.bereich)
        }
    }

    /// Anzahl aller Reinigungseintraege im Brain (alle Tage).
    var totalRecordCount: Int {
        brain.keys(prefix: "^REINIGUNG.RECORD.").filter { $0.hasSuffix(".VON") }.count
    }

    // MARK: - Retention / Purge

    /// Loescht Reinigungs-Records die aelter als `days` Tage sind.
    /// Reinigungsplaene (^REINIGUNG.PLAN.*) bleiben erhalten.
    /// Gibt die Anzahl geloeschter Datensaetze zurueck.
    @discardableResult
    func purgeOldRecords(olderThanDays days: Int = 180) -> Int {
        let cutoffDate = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let cutoffString = df.string(from: cutoffDate)

        let allKeys = brain.keys(prefix: "^REINIGUNG.RECORD.").filter { $0.hasSuffix(".VON") }
        var purgedCount = 0

        for key in allKeys {
            let parts = key.components(separatedBy: ".")
            guard parts.count == 5 else { continue }
            let datum = parts[2]

            if datum < cutoffString {
                let bereich = parts[3]
                brain.killTree(prefix: "^REINIGUNG.RECORD.\(datum).\(bereich)")
                purgedCount += 1
            }
        }

        if purgedCount > 0 {
            logger.info("Retention — \(purgedCount) Records aelter als \(days) Tage geloescht.")
            brain.auditTrail?.log(
                action: "RETENTION_PURGE",
                userId: "SYSTEM",
                details: "\(purgedCount) Reinigungs-Records aelter als \(days) Tage geloescht.",
                actorType: "system",
                objectType: "Reinigung",
                result: "OK"
            )
        }

        return purgedCount
    }

    // MARK: - Write

    func addSchedule(bereich: String, frequenz: String, zustaendig: String = "",
                     sopReference: String = "") {
        let p = "^REINIGUNG.PLAN.\(bereich)"
        brain.set("\(p).FREQUENZ", frequenz)
        brain.set("\(p).AKTIV", "true")
        if !zustaendig.isEmpty { brain.set("\(p).ZUSTAENDIG", zustaendig) }
        if !sopReference.isEmpty { brain.set("\(p).SOP", sopReference) }

        brain.auditTrail?.log(
            action: "REINIGUNG_PLAN_ERSTELLT",
            key: p,
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "Reinigungsplan '\(bereich)' (\(frequenz))",
            actorType: "user",
            objectType: "Reinigung",
            objectId: bereich,
            result: "OK"
        )

        refresh()
    }

    func recordCleaning(bereich: String, methode: String = "", mittel: String = "",
                        notizen: String = "") {
        let datum = todayString
        let p = "^REINIGUNG.RECORD.\(datum).\(bereich)"
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).VON", userId)
        brain.set("\(p).GEPRUEFT", "false")
        if !methode.isEmpty { brain.set("\(p).METHODE", methode) }
        if !mittel.isEmpty { brain.set("\(p).MITTEL", mittel) }
        if !notizen.isEmpty { brain.set("\(p).NOTIZEN", notizen) }

        brain.auditTrail?.log(
            action: "REINIGUNG_DURCHGEFUEHRT",
            key: p,
            userId: userId,
            details: "Bereich '\(bereich)' gereinigt",
            actorType: "user",
            objectType: "Reinigung",
            objectId: bereich,
            result: "OK"
        )

        refresh()
    }

    /// 4-Augen-Prinzip: Gegenkontrolle
    func verifyCleaning(datum: String, bereich: String) {
        let p = "^REINIGUNG.RECORD.\(datum).\(bereich)"
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"
        let df = ISO8601DateFormatter()

        brain.set("\(p).GEPRUEFT", "true")
        brain.set("\(p).PRUEFER", userId)
        brain.set("\(p).PRUEFZEIT", df.string(from: Date()))

        brain.auditTrail?.log(
            action: "REINIGUNG_GEPRUEFT",
            key: p,
            userId: userId,
            details: "4-Augen-Kontrolle: '\(bereich)' am \(datum)",
            actorType: "user",
            objectType: "Reinigung",
            objectId: bereich,
            result: "OK"
        )

        refresh()
    }
}
