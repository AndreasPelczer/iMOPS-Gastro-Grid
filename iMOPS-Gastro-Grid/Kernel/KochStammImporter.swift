//
//  KochStammImporter.swift
//  iMOPS-Gastro-Grid
//
//  Importiert den Zutaten-Stamm aus Andreas' eigenem Material (28.11.2026):
//    Resources/Koch_Zutaten.json      — 134 Zutaten mit Allergenen
//    Resources/Koch_Grundsaucen.json  —  20 Grundsaucen MIT Bestandteilen
//
//  HERKUNFT: beides abgeleitet aus "Der junge Hering" / AusbildungsSpielKoch,
//  © Andreas Pelczer / B.I.N.D.A. Verlag. Eigenes Material, keine Lizenzfrage.
//  Die Allergene standen dort als Prosa mit der Nummer aus Anhang II LMIV
//  ("Milch (Hauptallergen Nr. 7)") und wurden 1:1 auf die Codes A–N uebersetzt.
//
//  WARUM DAS WICHTIG IST:
//  Resources/Produkte.json enthaelt 850 GERICHTE (Bankett/Seubert) — also die
//  Ebene, deren Allergene der Aufroller ausrechnen SOLL. Was fehlte, war die
//  Ebene darunter: die Zutaten, aus denen gerechnet wird. Das ist diese Datei.
//
//  Die 20 Grundsaucen kommen als Produkt MIT Zutatenzeilen herein. Damit hat
//  der Aufroller ab dem ersten Start etwas zu rechnen — Bechamel ergibt A,G,
//  Mayonnaise C,J, und zwar gerechnet und nicht getippt.
//
//  Brain-Keys:
//    ^PRODUKT.{id}.{name,kategorie,allergene,zusatzstoffe,dataSource}
//    ^ZUTAT.{sauceID}.{index}.{name,menge,einheit}
//    ^SYS.KOCHSTAMM_VERSION   — Marke, damit nicht doppelt importiert wird
//

import Foundation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "KochStamm")

// MARK: - Dateiformat

struct KochZutat: Decodable {
    let id: String
    let name: String
    let kategorie: String
    let typ: String
    /// "A,G" oder "Keine" oder "" (leer = zu pruefen, sperrt den Aufroller)
    let allergene: String
    let zusatzstoffe: String
    let lagerung: String
    let saison: String
    let quelle: String
}

struct KochGrundsauce: Decodable {
    let id: String
    let name: String
    let typ: String
    let bestandteile: [String]
    let basis_roh: String
    let verwendung: String
    let quelle: String
}

// MARK: - Importer

@available(iOS 17.0, *)
enum KochStammImporter {

    /// Hochzaehlen, wenn sich die Dateien aendern — dann wird neu importiert.
    static let version = "2026-11-28.1"

    static var istImportiert: Bool {
        let marke: String? = TheBrain.shared.get("^SYS.KOCHSTAMM_VERSION")
        return marke == version
    }

    /// Importiert einmalig. Vorhandene Saetze werden NICHT ueberschrieben:
    /// was ein Mensch im Betrieb geaendert hat, bleibt stehen.
    @discardableResult
    static func importiereWennNoetig(bundle: Bundle = .main) -> (zutaten: Int, saucen: Int) {
        guard !istImportiert else {
            logger.debug("Koch-Stamm \(version) ist schon drin. Uebersprungen.")
            return (0, 0)
        }
        let ergebnis = importiere(bundle: bundle)
        TheBrain.shared.set("^SYS.KOCHSTAMM_VERSION", version)
        return ergebnis
    }

    @discardableResult
    static func importiere(bundle: Bundle = .main) -> (zutaten: Int, saucen: Int) {
        let brain = TheBrain.shared
        var nZutaten = 0, nSaucen = 0

        // --- Zutaten
        for z in lade([KochZutat].self, "Koch_Zutaten", bundle: bundle) ?? [] {
            let p = "^PRODUKT.\(z.id)"
            // Nicht ueberschreiben: der Betrieb hat Vorrang vor der Lieferung.
            if let vorhanden: String = brain.get("\(p).name"), !vorhanden.isEmpty { continue }
            brain.set("\(p).name", z.name)
            brain.set("\(p).kategorie", z.kategorie)
            brain.set("\(p).beschreibung", beschreibung(z))
            brain.set("\(p).allergene", z.allergene)
            brain.set("\(p).zusatzstoffe", z.zusatzstoffe)
            brain.set("\(p).dataSource", z.quelle)
            nZutaten += 1
        }

        // --- Grundsaucen: Produkt + Zutatenzeilen
        for s in lade([KochGrundsauce].self, "Koch_Grundsaucen", bundle: bundle) ?? [] {
            let p = "^PRODUKT.\(s.id)"
            if let vorhanden: String = brain.get("\(p).name"), !vorhanden.isEmpty { continue }
            brain.set("\(p).name", s.name)
            brain.set("\(p).kategorie", s.typ.isEmpty ? "Grundsauce" : s.typ)
            brain.set("\(p).beschreibung", s.verwendung.isEmpty ? s.basis_roh : s.verwendung)
            // Bewusst LEER: die Allergene einer Grundsauce werden aus ihren
            // Zutaten gerechnet, nicht hier behauptet.
            brain.set("\(p).allergene", "")
            brain.set("\(p).zusatzstoffe", "")
            brain.set("\(p).dataSource", s.quelle)

            for (i, teil) in s.bestandteile.enumerated() {
                let z = "^ZUTAT.\(s.id).\(String(format: "%02d", i))"
                brain.set("\(z).name", teil)
                brain.set("\(z).menge", "")
                brain.set("\(z).einheit", "")
            }
            nSaucen += 1
        }

        brain.auditTrail?.log(
            action: "KOCHSTAMM_IMPORT",
            key: "^PRODUKT",
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "\(nZutaten) Zutaten, \(nSaucen) Grundsaucen aus 'Der junge Hering' (\(version))",
            actorType: "system",
            objectType: "Stammdaten",
            result: "OK"
        )
        logger.info("Koch-Stamm importiert: \(nZutaten) Zutaten, \(nSaucen) Saucen")
        return (nZutaten, nSaucen)
    }

    // MARK: - Helfer

    private static func beschreibung(_ z: KochZutat) -> String {
        var teile: [String] = []
        if !z.typ.isEmpty { teile.append(z.typ) }
        if !z.lagerung.isEmpty { teile.append("Lagerung: \(z.lagerung)") }
        if !z.saison.isEmpty { teile.append("Saison: \(z.saison)") }
        return teile.joined(separator: " | ")
    }

    private static func lade<T: Decodable>(_ typ: T.Type, _ name: String, bundle: Bundle) -> T? {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            logger.error("\(name).json nicht im Bundle gefunden")
            return nil
        }
        do {
            return try JSONDecoder().decode(typ, from: Data(contentsOf: url))
        } catch {
            logger.error("\(name).json nicht lesbar: \(error.localizedDescription)")
            return nil
        }
    }
}
