//
//  RezeptStore.swift
//  iMOPS-Gastro-Grid
//
//  Schreibt Rezepte. Bisher konnte die App Zutatenzeilen nur LESEN
//  (KernelIngredient.loadForProduct) — es gab keinen Weg, eine anzulegen.
//  Das war der Grund, warum der Allergen-Aufroller nichts zu rechnen hatte.
//
//  Ein "Rezept" ist in diesem Modell kein eigenes Ding, sondern ein Produkt
//  mit Zutatenzeilen:
//    ^PRODUKT.{id}.{name,kategorie,...}        das Gericht
//    ^ZUTAT.{id}.{NN}.{name,menge,einheit}     seine Zeilen
//
//  Die Indizes sind zweistellig und werden beim Loeschen NICHT nachgezogen —
//  Luecken sind erlaubt (loadForProduct sortiert und ueberspringt sie). Ein
//  Nachziehen wuerde Schluessel umschreiben, die im Journal stehen.
//

import Foundation
import Observation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Rezept")

// MARK: - Was die Oberflaeche braucht

@available(iOS 17.0, *)
struct RezeptUebersicht: Identifiable {
    let id: String
    let name: String
    let kategorie: String
    let anzahlZeilen: Int
    /// Gerechnetes Ergebnis — nil, wenn noch keine Zutaten hinterlegt sind.
    let ergebnis: AufrollErgebnis?
    /// Was im AllergenStore von Hand getippt wurde, sofern auffindbar.
    let abgleich: AllergenAufroller.Abgleich?

    var istVollstaendig: Bool { ergebnis?.istVollstaendig ?? false }
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class RezeptStore {

    private let brain = TheBrain.shared

    var rezepte: [RezeptUebersicht] = []
    /// Nur Gerichte mit Zutaten, oder alle Produkte?
    var nurMitZutaten = true

    // MARK: Lesen

    func refresh() {
        let handliste = AllergenStore()
        handliste.refresh()

        rezepte = KernelProduct.loadAll().compactMap { produkt in
            let zeilen = KernelIngredient.loadForProduct(productID: produkt.id)
            if nurMitZutaten && zeilen.isEmpty { return nil }

            let ergebnis = zeilen.isEmpty ? nil
                : AllergenAufrollBruecke.rolleAuf(rezeptID: produkt.id, schreiben: false)

            var abgleich: AllergenAufroller.Abgleich?
            if let e = ergebnis {
                let gesucht = ZutatName.normalisiert(produkt.name)
                if let getippt = handliste.rezepte.first(where: {
                    ZutatName.normalisiert($0.name) == gesucht
                }) {
                    abgleich = AllergenAufroller.abgleich(gerechnet: e, getippt: getippt.enthaelt)
                }
            }

            return RezeptUebersicht(
                id: produkt.id, name: produkt.name, kategorie: produkt.kategorie,
                anzahlZeilen: zeilen.count, ergebnis: ergebnis, abgleich: abgleich
            )
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func zeilen(rezeptID: String) -> [KernelIngredient] {
        KernelIngredient.loadForProduct(productID: rezeptID)
    }

    func ergebnis(rezeptID: String) -> AufrollErgebnis? {
        AllergenAufrollBruecke.rolleAuf(rezeptID: rezeptID, schreiben: false)
    }

    // MARK: Zutatenzeilen schreiben

    /// Naechster freier Index. Zweistellig, damit die Sortierung als Text stimmt.
    private func naechsterIndex(rezeptID: String) -> String {
        let benutzt = brain.keys(prefix: "^ZUTAT.\(rezeptID).")
            .compactMap { key -> Int? in
                let teile = key.components(separatedBy: ".")
                guard teile.count >= 4 else { return nil }
                return Int(teile[2])
            }
        return String(format: "%02d", (benutzt.max() ?? -1) + 1)
    }

    /// Haengt eine Zutat an. Gibt den Index zurueck, oder nil bei leerem Namen.
    @discardableResult
    func zutatAnhaengen(rezeptID: String, name: String,
                        menge: String = "", einheit: String = "") -> String? {
        let saubererName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !saubererName.isEmpty, !rezeptID.isEmpty else { return nil }

        let idx = naechsterIndex(rezeptID: rezeptID)
        schreibe(rezeptID: rezeptID, index: idx,
                 name: saubererName, menge: menge, einheit: einheit)
        protokolliere("ZUTAT_ANGELEGT", rezeptID: rezeptID,
                      details: "\(saubererName) \(menge) \(einheit)".trimmingCharacters(in: .whitespaces))
        return idx
    }

    func zutatAendern(rezeptID: String, index: String, name: String,
                      menge: String, einheit: String) {
        let saubererName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !saubererName.isEmpty else { return }
        schreibe(rezeptID: rezeptID, index: index,
                 name: saubererName, menge: menge, einheit: einheit)
        protokolliere("ZUTAT_GEAENDERT", rezeptID: rezeptID, details: "\(index): \(saubererName)")
    }

    func zutatLoeschen(rezeptID: String, index: String) {
        let name: String = brain.get("^ZUTAT.\(rezeptID).\(index).name") ?? ""
        brain.killTree(prefix: "^ZUTAT.\(rezeptID).\(index)")
        protokolliere("ZUTAT_GELOESCHT", rezeptID: rezeptID, details: "\(index): \(name)")
    }

    private func schreibe(rezeptID: String, index: String,
                          name: String, menge: String, einheit: String) {
        let p = "^ZUTAT.\(rezeptID).\(index)"
        brain.set("\(p).name", name)
        brain.set("\(p).menge", menge)
        brain.set("\(p).einheit", einheit)
    }

    // MARK: Gerichte anlegen

    /// Legt ein neues Gericht an. Das Allergenfeld bleibt LEER —
    /// die Angabe wird gerechnet, nicht beim Anlegen behauptet.
    @discardableResult
    func neuesRezept(name: String, kategorie: String = "Eigene Rezeptur") -> String? {
        let saubererName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !saubererName.isEmpty else { return nil }

        let id = "R-" + UUID().uuidString.prefix(8).uppercased()
        let p = "^PRODUKT.\(id)"
        let wer: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"
        brain.set("\(p).name", saubererName)
        brain.set("\(p).kategorie", kategorie)
        brain.set("\(p).allergene", "")
        brain.set("\(p).zusatzstoffe", "")
        brain.set("\(p).dataSource", "Im Betrieb angelegt von \(wer)")
        protokolliere("REZEPT_ANGELEGT", rezeptID: id, details: saubererName)
        return id
    }

    // MARK: Zuordnung bestaetigen

    /// Ein Mensch entscheidet, welches Produkt eine Zutat ist.
    /// Danach wird fuer diesen Namen nie wieder geraten.
    func bestaetige(zutatName: String, produktID: String) {
        AllergenAufrollBruecke.bestaetige(zutatName: zutatName, produktID: produktID)
    }

    /// Kandidaten fuer eine noch offene Zutat — zum Auswaehlen in der Oberflaeche.
    func kandidaten(fuer zutatName: String, maximal: Int = 20) -> [KernelProduct] {
        let gesucht = ZutatName.normalisiert(zutatName)
        guard !gesucht.isEmpty else { return [] }
        return KernelProduct.loadAll().filter { p in
            let n = ZutatName.normalisiert(p.name)
            return !n.isEmpty && (ZutatName.enthaeltGanzeWorte(n, gesucht)
                                  || ZutatName.enthaeltGanzeWorte(gesucht, n))
        }
        .sorted { $0.name.count < $1.name.count }
        .prefix(maximal)
        .map { $0 }
    }

    // MARK: Protokoll

    private func protokolliere(_ aktion: String, rezeptID: String, details: String) {
        let wer: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"
        brain.auditTrail?.log(
            action: aktion, key: "^ZUTAT.\(rezeptID)", userId: wer,
            details: details, actorType: "user", objectType: "Rezept",
            objectId: rezeptID, result: "OK"
        )
        logger.debug("\(aktion) an \(rezeptID): \(details)")
    }
}
