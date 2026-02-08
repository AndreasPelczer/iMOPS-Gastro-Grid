//
//  InternalAuditStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Internes Audit-Modul (C.2)
//  Alles durch TheBrain — kein SwiftData.
//
//  Naming: "IFS-Audit" (internes Audit = physische Begehung)
//  vs. "AuditTrail" (technischer Hash-Chain-Log)
//
//  Key-Schema:
//  ^IFSAUDIT.{ID}.DATUM
//  ^IFSAUDIT.{ID}.BEREICH              // Auditierter Bereich
//  ^IFSAUDIT.{ID}.AUDITOR
//  ^IFSAUDIT.{ID}.QUALIFIKATION        // Auditor-Qualifikation
//  ^IFSAUDIT.{ID}.CHECKLISTE           // Checklisten-ID
//  ^IFSAUDIT.{ID}.SCORE                // 0-100%
//  ^IFSAUDIT.{ID}.ABWEICHUNGEN_ANZAHL
//  ^IFSAUDIT.{ID}.STATUS               // "geplant", "durchgefuehrt", "abgeschlossen"
//  ^IFSAUDIT.{ID}.ABGESCHLOSSEN_AM
//
//  ^ABWEICHUNG.{ID}.AUDIT_ID
//  ^ABWEICHUNG.{ID}.BESCHREIBUNG
//  ^ABWEICHUNG.{ID}.SCHWERE             // "minor", "major", "critical"
//  ^ABWEICHUNG.{ID}.BEREICH
//  ^ABWEICHUNG.{ID}.IFS_REFERENZ         // z.B. "IFS 4.2.1"
//  ^ABWEICHUNG.{ID}.MASSNAHME
//  ^ABWEICHUNG.{ID}.VERANTWORTLICH
//  ^ABWEICHUNG.{ID}.FAELLIG              // ISO-Datum
//  ^ABWEICHUNG.{ID}.GESCHLOSSEN_AM       // ISO-Datum
//  ^ABWEICHUNG.{ID}.GESCHLOSSEN_VON
//  ^ABWEICHUNG.{ID}.WIRKSAMKEIT_GEPRUEFT // "true"/"false"
//  ^ABWEICHUNG.{ID}.WIRKSAMKEIT_DATUM
//  ^ABWEICHUNG.{ID}.WIRKSAMKEIT_NOTIZEN
//

import Foundation
import Observation

// MARK: - Data Structs

struct IFSAuditData: Identifiable {
    let id: String
    var datum: String
    var bereich: String
    var auditor: String
    var qualifikation: String
    var checkliste: String
    var score: Double
    var abweichungenAnzahl: Int
    var status: String              // "geplant", "durchgefuehrt", "abgeschlossen"
    var abgeschlossenAm: String
}

struct DeviationData: Identifiable {
    let id: String
    var auditId: String
    var beschreibung: String
    var schwere: String             // "minor", "major", "critical"
    var bereich: String
    var ifsReferenz: String
    var massnahme: String
    var verantwortlich: String
    var faellig: String             // ISO-Datum
    var geschlossenAm: String
    var geschlossenVon: String
    var wirksamkeitGeprueft: Bool
    var wirksamkeitDatum: String
    var wirksamkeitNotizen: String

    var istOffen: Bool { geschlossenAm.isEmpty }

    var istUeberfaellig: Bool {
        guard geschlossenAm.isEmpty, !faellig.isEmpty else { return false }
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        guard let due = df.date(from: faellig) else { return false }
        return due < Date()
    }
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class InternalAuditStore {
    private let brain = TheBrain.shared

    var audits: [IFSAuditData] = []
    var deviations: [DeviationData] = []

    // MARK: - Read

    func refresh() {
        loadAudits()
        loadDeviations()
    }

    private func loadAudits() {
        let keys = brain.keys(prefix: "^IFSAUDIT.")
            .filter { $0.hasSuffix(".DATUM") }

        audits = keys.compactMap { key -> IFSAuditData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 3 else { return nil }
            let id = parts[1]
            let p = "^IFSAUDIT.\(id)"

            guard let datum: String = brain.get("\(p).DATUM") else { return nil }

            return IFSAuditData(
                id: id,
                datum: datum,
                bereich: brain.get("\(p).BEREICH") ?? "",
                auditor: brain.get("\(p).AUDITOR") ?? "",
                qualifikation: brain.get("\(p).QUALIFIKATION") ?? "",
                checkliste: brain.get("\(p).CHECKLISTE") ?? "",
                score: brain.get("\(p).SCORE") ?? 0,
                abweichungenAnzahl: brain.get("\(p).ABWEICHUNGEN_ANZAHL") ?? 0,
                status: brain.get("\(p).STATUS") ?? "geplant",
                abgeschlossenAm: brain.get("\(p).ABGESCHLOSSEN_AM") ?? ""
            )
        }.sorted { $0.datum > $1.datum }
    }

    private func loadDeviations() {
        let keys = brain.keys(prefix: "^ABWEICHUNG.")
            .filter { $0.hasSuffix(".BESCHREIBUNG") }

        deviations = keys.compactMap { key -> DeviationData? in
            let parts = key.components(separatedBy: ".")
            guard parts.count == 3 else { return nil }
            let id = parts[1]
            let p = "^ABWEICHUNG.\(id)"

            guard let beschreibung: String = brain.get("\(p).BESCHREIBUNG") else { return nil }

            return DeviationData(
                id: id,
                auditId: brain.get("\(p).AUDIT_ID") ?? "",
                beschreibung: beschreibung,
                schwere: brain.get("\(p).SCHWERE") ?? "minor",
                bereich: brain.get("\(p).BEREICH") ?? "",
                ifsReferenz: brain.get("\(p).IFS_REFERENZ") ?? "",
                massnahme: brain.get("\(p).MASSNAHME") ?? "",
                verantwortlich: brain.get("\(p).VERANTWORTLICH") ?? "",
                faellig: brain.get("\(p).FAELLIG") ?? "",
                geschlossenAm: brain.get("\(p).GESCHLOSSEN_AM") ?? "",
                geschlossenVon: brain.get("\(p).GESCHLOSSEN_VON") ?? "",
                wirksamkeitGeprueft: (brain.get("\(p).WIRKSAMKEIT_GEPRUEFT") as String?) == "true",
                wirksamkeitDatum: brain.get("\(p).WIRKSAMKEIT_DATUM") ?? "",
                wirksamkeitNotizen: brain.get("\(p).WIRKSAMKEIT_NOTIZEN") ?? ""
            )
        }.sorted { $0.faellig < $1.faellig }
    }

    var offeneAbweichungen: [DeviationData] {
        deviations.filter { $0.istOffen }
    }

    var ueberfaelligeAbweichungen: [DeviationData] {
        deviations.filter { $0.istUeberfaellig }
    }

    // MARK: - Write: Audits

    func planAudit(datum: String, bereich: String, auditor: String = "",
                   qualifikation: String = "") {
        let id = UUID().uuidString.prefix(8).uppercased()
        let p = "^IFSAUDIT.\(id)"
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).DATUM", datum)
        brain.set("\(p).BEREICH", bereich)
        brain.set("\(p).STATUS", "geplant")
        if !auditor.isEmpty { brain.set("\(p).AUDITOR", auditor) }
        if !qualifikation.isEmpty { brain.set("\(p).QUALIFIKATION", qualifikation) }

        brain.auditTrail?.log(
            action: "IFSAUDIT_GEPLANT",
            key: p,
            userId: userId,
            details: "Audit geplant: \(bereich) am \(datum)",
            actorType: "user",
            objectType: "IFSAudit",
            objectId: String(id),
            result: "OK"
        )

        refresh()
    }

    func startAudit(auditId: String) {
        brain.set("^IFSAUDIT.\(auditId).STATUS", "durchgefuehrt")

        brain.auditTrail?.log(
            action: "IFSAUDIT_GESTARTET",
            key: "^IFSAUDIT.\(auditId)",
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            actorType: "user",
            objectType: "IFSAudit",
            objectId: auditId,
            result: "OK"
        )

        refresh()
    }

    func completeAudit(auditId: String, score: Double, abweichungen: Int) {
        let p = "^IFSAUDIT.\(auditId)"
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]

        brain.set("\(p).STATUS", "abgeschlossen")
        brain.set("\(p).SCORE", score)
        brain.set("\(p).ABWEICHUNGEN_ANZAHL", abweichungen)
        brain.set("\(p).ABGESCHLOSSEN_AM", df.string(from: Date()))

        brain.auditTrail?.log(
            action: "IFSAUDIT_ABGESCHLOSSEN",
            key: p,
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "Score: \(String(format: "%.0f", score))%, \(abweichungen) Abweichungen",
            actorType: "user",
            objectType: "IFSAudit",
            objectId: auditId,
            result: "OK"
        )

        refresh()
    }

    // MARK: - Write: Abweichungen

    func addDeviation(auditId: String, beschreibung: String, schwere: String,
                      bereich: String, ifsReferenz: String = "",
                      massnahme: String = "", verantwortlich: String = "",
                      faellig: String = "") {
        let id = UUID().uuidString.prefix(8).uppercased()
        let p = "^ABWEICHUNG.\(id)"
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).AUDIT_ID", auditId)
        brain.set("\(p).BESCHREIBUNG", beschreibung)
        brain.set("\(p).SCHWERE", schwere)
        brain.set("\(p).BEREICH", bereich)
        if !ifsReferenz.isEmpty { brain.set("\(p).IFS_REFERENZ", ifsReferenz) }
        if !massnahme.isEmpty { brain.set("\(p).MASSNAHME", massnahme) }
        if !verantwortlich.isEmpty { brain.set("\(p).VERANTWORTLICH", verantwortlich) }
        if !faellig.isEmpty { brain.set("\(p).FAELLIG", faellig) }

        brain.auditTrail?.log(
            action: "ABWEICHUNG_ERFASST",
            key: p,
            userId: userId,
            details: "\(schwere): \(beschreibung.prefix(60))",
            actorType: "user",
            objectType: "Abweichung",
            objectId: String(id),
            result: "OK"
        )

        refresh()
    }

    func closeDeviation(deviationId: String) {
        let p = "^ABWEICHUNG.\(deviationId)"
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).GESCHLOSSEN_AM", df.string(from: Date()))
        brain.set("\(p).GESCHLOSSEN_VON", userId)

        brain.auditTrail?.log(
            action: "ABWEICHUNG_GESCHLOSSEN",
            key: p,
            userId: userId,
            actorType: "user",
            objectType: "Abweichung",
            objectId: deviationId,
            result: "OK"
        )

        refresh()
    }

    func verifyEffectiveness(deviationId: String, notizen: String = "") {
        let p = "^ABWEICHUNG.\(deviationId)"
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).WIRKSAMKEIT_GEPRUEFT", "true")
        brain.set("\(p).WIRKSAMKEIT_DATUM", df.string(from: Date()))
        if !notizen.isEmpty { brain.set("\(p).WIRKSAMKEIT_NOTIZEN", notizen) }

        brain.auditTrail?.log(
            action: "ABWEICHUNG_WIRKSAMKEIT",
            key: p,
            userId: userId,
            details: "Wirksamkeit geprüft",
            actorType: "user",
            objectType: "Abweichung",
            objectId: deviationId,
            result: "OK"
        )

        refresh()
    }
}
