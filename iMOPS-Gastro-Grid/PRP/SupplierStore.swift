//
//  SupplierStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Lieferantenbewertung (A.3)
//  Alles durch TheBrain — kein SwiftData.
//
//  Key-Schema:
//  ^LIEFERANT.{ID}.NAME
//  ^LIEFERANT.{ID}.KATEGORIE        // "Fleisch", "Gemüse", "Molkerei"
//  ^LIEFERANT.{ID}.KONTAKT
//  ^LIEFERANT.{ID}.TELEFON
//  ^LIEFERANT.{ID}.EMAIL
//  ^LIEFERANT.{ID}.ADRESSE
//  ^LIEFERANT.{ID}.ZERTIFIKAT.TYP   // "Bio", "IFS", "FSSC"
//  ^LIEFERANT.{ID}.ZERTIFIKAT.BIS   // ISO-Datum
//  ^LIEFERANT.{ID}.AKTIV            // "true"/"false"
//  ^LIEFERANT.{ID}.NOTIZEN
//  ^LIEFERANT.{ID}.BEWERTUNG.{DATUM}.QUALITAET      // 0-100
//  ^LIEFERANT.{ID}.BEWERTUNG.{DATUM}.LIEFERTREUE     // 0-100
//  ^LIEFERANT.{ID}.BEWERTUNG.{DATUM}.DOKUMENTATION   // 0-100
//  ^LIEFERANT.{ID}.BEWERTUNG.{DATUM}.COMPLIANCE      // 0-100
//  ^LIEFERANT.{ID}.BEWERTUNG.{DATUM}.GESAMT           // Durchschnitt
//  ^LIEFERANT.{ID}.BEWERTUNG.{DATUM}.RATING           // A/B/C/D
//  ^LIEFERANT.{ID}.BEWERTUNG.{DATUM}.BEWERTER
//

import Foundation
import Observation

// MARK: - Data Structs

struct SupplierData: Identifiable {
    let id: String
    var name: String
    var kategorie: String
    var kontakt: String
    var telefon: String
    var email: String
    var adresse: String
    var zertifikatTyp: String
    var zertifikatBis: String       // ISO-Datum als String
    var aktiv: Bool
    var notizen: String
    var letztesRating: String?      // A/B/C/D

    var zertifikatAbgelaufen: Bool {
        guard !zertifikatBis.isEmpty else { return false }
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        guard let bis = df.date(from: zertifikatBis) else { return false }
        return bis < Date()
    }
}

struct EvaluationData: Identifiable {
    var id: String { datum }
    let datum: String               // ISO-Datum
    var qualitaet: Double
    var liefertreue: Double
    var dokumentation: Double
    var compliance: Double
    var bewerter: String

    var gesamt: Double {
        (qualitaet + liefertreue + dokumentation + compliance) / 4.0
    }

    var rating: String {
        switch gesamt {
        case 90...100: return "A"
        case 75..<90: return "B"
        case 60..<75: return "C"
        default: return "D"
        }
    }
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class SupplierStore {
    private let brain = TheBrain.shared

    var suppliers: [SupplierData] = []

    // MARK: - Read

    func refresh() {
        let nameKeys = brain.keys(prefix: "^LIEFERANT.")
            .filter { $0.hasSuffix(".NAME") }

        suppliers = nameKeys.compactMap { key -> SupplierData? in
            // ^LIEFERANT.{ID}.NAME → extract ID
            let parts = key.components(separatedBy: ".")
            guard parts.count == 3 else { return nil }
            let id = parts[1]
            return loadSupplier(id: id)
        }
    }

    func loadSupplier(id: String) -> SupplierData? {
        guard let name: String = brain.get("^LIEFERANT.\(id).NAME") else { return nil }

        // Letztes Rating finden
        let bewertungKeys = brain.keys(prefix: "^LIEFERANT.\(id).BEWERTUNG.")
            .filter { $0.hasSuffix(".RATING") }
        let letztesRating: String? = bewertungKeys.last.flatMap { brain.get($0) }

        return SupplierData(
            id: id,
            name: name,
            kategorie: brain.get("^LIEFERANT.\(id).KATEGORIE") ?? "",
            kontakt: brain.get("^LIEFERANT.\(id).KONTAKT") ?? "",
            telefon: brain.get("^LIEFERANT.\(id).TELEFON") ?? "",
            email: brain.get("^LIEFERANT.\(id).EMAIL") ?? "",
            adresse: brain.get("^LIEFERANT.\(id).ADRESSE") ?? "",
            zertifikatTyp: brain.get("^LIEFERANT.\(id).ZERTIFIKAT.TYP") ?? "",
            zertifikatBis: brain.get("^LIEFERANT.\(id).ZERTIFIKAT.BIS") ?? "",
            aktiv: (brain.get("^LIEFERANT.\(id).AKTIV") as String?) == "true",
            notizen: brain.get("^LIEFERANT.\(id).NOTIZEN") ?? "",
            letztesRating: letztesRating
        )
    }

    func loadEvaluations(supplierId: String) -> [EvaluationData] {
        // Alle Bewertungs-Datums-Keys finden
        let keys = brain.keys(prefix: "^LIEFERANT.\(supplierId).BEWERTUNG.")
            .filter { $0.hasSuffix(".QUALITAET") }

        return keys.compactMap { key -> EvaluationData? in
            // ^LIEFERANT.{ID}.BEWERTUNG.{DATUM}.QUALITAET → extract DATUM
            let parts = key.components(separatedBy: ".")
            guard parts.count == 5 else { return nil }
            let datum = parts[3]
            let prefix = "^LIEFERANT.\(supplierId).BEWERTUNG.\(datum)"

            return EvaluationData(
                datum: datum,
                qualitaet: brain.get("\(prefix).QUALITAET") ?? 0,
                liefertreue: brain.get("\(prefix).LIEFERTREUE") ?? 0,
                dokumentation: brain.get("\(prefix).DOKUMENTATION") ?? 0,
                compliance: brain.get("\(prefix).COMPLIANCE") ?? 0,
                bewerter: brain.get("\(prefix).BEWERTER") ?? ""
            )
        }.sorted { $0.datum > $1.datum }
    }

    // MARK: - Write

    func addSupplier(name: String, kategorie: String, kontakt: String = "",
                     telefon: String = "", email: String = "", adresse: String = "",
                     zertifikatTyp: String = "", zertifikatBis: String = "",
                     notizen: String = "") {
        let id = UUID().uuidString.prefix(8).uppercased()
        let p = "^LIEFERANT.\(id)"

        brain.set("\(p).NAME", name)
        brain.set("\(p).KATEGORIE", kategorie)
        brain.set("\(p).AKTIV", "true")

        if !kontakt.isEmpty { brain.set("\(p).KONTAKT", kontakt) }
        if !telefon.isEmpty { brain.set("\(p).TELEFON", telefon) }
        if !email.isEmpty { brain.set("\(p).EMAIL", email) }
        if !adresse.isEmpty { brain.set("\(p).ADRESSE", adresse) }
        if !zertifikatTyp.isEmpty { brain.set("\(p).ZERTIFIKAT.TYP", zertifikatTyp) }
        if !zertifikatBis.isEmpty { brain.set("\(p).ZERTIFIKAT.BIS", zertifikatBis) }
        if !notizen.isEmpty { brain.set("\(p).NOTIZEN", notizen) }

        brain.auditTrail?.log(
            action: "LIEFERANT_ERSTELLT",
            key: p,
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "Lieferant '\(name)' angelegt",
            actorType: "user",
            objectType: "Lieferant",
            objectId: String(id),
            result: "OK"
        )

        refresh()
    }

    func addEvaluation(supplierId: String, qualitaet: Double, liefertreue: Double,
                       dokumentation: Double, compliance: Double, bewerter: String) {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let datum = df.string(from: Date())
        let p = "^LIEFERANT.\(supplierId).BEWERTUNG.\(datum)"

        brain.set("\(p).QUALITAET", qualitaet)
        brain.set("\(p).LIEFERTREUE", liefertreue)
        brain.set("\(p).DOKUMENTATION", dokumentation)
        brain.set("\(p).COMPLIANCE", compliance)
        brain.set("\(p).BEWERTER", bewerter)

        let gesamt = (qualitaet + liefertreue + dokumentation + compliance) / 4.0
        brain.set("\(p).GESAMT", gesamt)

        let rating: String
        switch gesamt {
        case 90...100: rating = "A"
        case 75..<90: rating = "B"
        case 60..<75: rating = "C"
        default: rating = "D"
        }
        brain.set("\(p).RATING", rating)

        brain.auditTrail?.log(
            action: "LIEFERANT_BEWERTET",
            key: p,
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "Rating \(rating) (Score: \(String(format: "%.0f", gesamt)))",
            actorType: "user",
            objectType: "Lieferant",
            objectId: supplierId,
            result: "OK"
        )

        refresh()
    }

    func deactivateSupplier(id: String) {
        brain.set("^LIEFERANT.\(id).AKTIV", "false")

        brain.auditTrail?.log(
            action: "LIEFERANT_DEAKTIVIERT",
            key: "^LIEFERANT.\(id)",
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            actorType: "user",
            objectType: "Lieferant",
            objectId: id,
            result: "OK"
        )

        refresh()
    }
}
