//
//  AushangMatrix.swift
//  iMOPS-Gastro-Grid
//
//  Die Menü-Matrix: Gerichte × 14 Allergene, der Überblick für den Gast
//  am Buffet (29.11.2026).
//
//  Sie ist eine ANSICHT, keine zweite Wahrheit. Die Aufzeichnung nach
//  § 4 Abs. 4 LMIDV bleibt das Einzelblatt (AushangBlatt); die Matrix wird
//  aus denselben Ergebnissen gebaut und darf nie mehr behaupten als jenes.
//
//  Die gefährlichste Stelle einer solchen Tabelle ist der Gedankenstrich:
//  in fast jeder Kantinen-Matrix heißt "–" sowohl "enthält nicht" als auch
//  "haben wir nie geprüft". Hier nicht. Ein Gericht ohne lückenloses,
//  abgezeichnetes Ergebnis bekommt keine Zeile aus Strichen, sondern
//  steht als "in Prüfung" da.
//
//  Rein: kein SwiftUI, kein TheBrain, kein PDF.
//

import Foundation

// MARK: - Eine Zeile

struct MatrixZeile: Equatable, Identifiable {
    /// Laufende Nummer auf dem Aushang ("01"), nicht die Rezept-ID.
    let nummer: String
    let gericht: String
    let rezeptID: String

    /// Solange das zutrifft, gibt es keine Kreuze — nur diesen Zustand.
    let inPruefung: Bool
    /// Warum. Steht nicht auf dem Gästeblatt, aber auf dem Bildschirm der Küche.
    let grund: String?

    /// Nur gesetzt, wenn `inPruefung == false`.
    let codes: [String]
    let zusatzNummern: [Int]
    /// "A: Weizen", "H: Haselnuss" — Anhang II verlangt die Art.
    let artFussnoten: [String]

    var id: String { rezeptID }

    func enthaelt(_ code: String) -> Bool { !inPruefung && codes.contains(code) }
}

// MARK: - Das ganze Blatt

struct AushangMatrix: Equatable {
    let betrieb: String
    let anschrift: String
    let stand: String
    let zeilen: [MatrixZeile]

    /// Alle 14, in der Reihenfolge des Anhangs II — die Kopfzeile der Tabelle.
    let legendeAllergene: [(code: String, text: String)]
    /// NUR die Kennzahlen, die auf diesem Blatt wirklich vorkommen, mit dem
    /// Klartext aus `ZusatzstoffTabelle`. Nie von Hand getippt: sonst sagt die
    /// Legende etwas anderes als die Rechnung.
    let legendeZusatz: [(nummer: Int, klartext: String)]

    var anzahlInPruefung: Int { zeilen.filter(\.inPruefung).count }
    var hatGeprüfteZeilen: Bool { zeilen.contains { !$0.inPruefung } }

    static func == (l: AushangMatrix, r: AushangMatrix) -> Bool {
        l.betrieb == r.betrieb && l.anschrift == r.anschrift && l.stand == r.stand
            && l.zeilen == r.zeilen
            && l.legendeAllergene.map(\.code) == r.legendeAllergene.map(\.code)
            && l.legendeZusatz.map(\.nummer) == r.legendeZusatz.map(\.nummer)
    }
}

// MARK: - Der Bauer

enum AushangMatrixBauer {

    /// Ein Gericht, so wie es in die Matrix geht.
    struct Eingang {
        let ergebnis: AufrollErgebnis
        /// Gültige Abzeichnung, oder nil. Eine hinfällige zählt als keine.
        let abgezeichnetVon: String?
    }

    static func baue(gerichte: [Eingang], betrieb: String, anschrift: String,
                     stand: String) -> AushangMatrix {

        var zeilen: [MatrixZeile] = []
        var benutzteNummern = Set<Int>()

        for (i, g) in gerichte.enumerated() {
            let nummer = String(format: "%02d", i + 1)
            let e = g.ergebnis

            // 1) Unvollstaendig -> in Pruefung. Keine Kreuze, keine Striche.
            if !e.istVollstaendig {
                zeilen.append(MatrixZeile(nummer: nummer, gericht: e.rezeptName,
                                          rezeptID: e.rezeptID, inPruefung: true,
                                          grund: e.befundSatz, codes: [], zusatzNummern: [],
                                          artFussnoten: []))
                continue
            }

            // 2) Nicht abgezeichnet -> ebenfalls in Pruefung. Was auf dem
            //    Einzelblatt eine Unterschrift braucht, braucht sie hier auch.
            guard let wer = g.abgezeichnetVon,
                  !wer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                zeilen.append(MatrixZeile(nummer: nummer, gericht: e.rezeptName,
                                          rezeptID: e.rezeptID, inPruefung: true,
                                          grund: "Noch nicht abgezeichnet — die Küchenleitung "
                                                 + "muss das Ergebnis prüfen und freigeben.",
                                          codes: [], zusatzNummern: [], artFussnoten: []))
                continue
            }

            // 3) Kennzahl 5 bringt Allergen L mit — dieselbe Regel wie beim Blatt.
            var codes = e.allergene
            if e.zusatzstoffNummern.contains(5), !codes.contains("L") { codes.append("L") }
            codes.sort()

            // 4) Anhang II: bei A und H die Art als Fussnote, weil sie in kein
            //    Kreuzchen passt. Ist sie nicht erkennbar -> in Pruefung,
            //    genau wie beim Einzelblatt. Kein stilles Verallgemeinern.
            let namen = e.zeilen.map(\.zutat.name)
            var fussnoten: [String] = []
            var artFehlt: String?
            for code in codes where AnhangII.wortlaute[code]?.artNoetig == true {
                let arten = ArtErkennung.arten(code: code, zutatennamen: namen)
                if arten.isEmpty { artFehlt = AushangBauer.artFehltSatz(code: code); break }
                fussnoten.append("\(code): \(arten.joined(separator: ", "))")
            }
            if let artFehlt {
                zeilen.append(MatrixZeile(nummer: nummer, gericht: e.rezeptName,
                                          rezeptID: e.rezeptID, inPruefung: true,
                                          grund: artFehlt, codes: [], zusatzNummern: [],
                                          artFussnoten: []))
                continue
            }

            benutzteNummern.formUnion(e.zusatzstoffNummern)
            zeilen.append(MatrixZeile(nummer: nummer, gericht: e.rezeptName,
                                      rezeptID: e.rezeptID, inPruefung: false, grund: nil,
                                      codes: codes, zusatzNummern: e.zusatzstoffNummern.sorted(),
                                      artFussnoten: fussnoten))
        }

        let legendeA = alleCodes.map { (code: $0, text: AnhangII.wortlaute[$0]?.text ?? $0) }
        let legendeZ = benutzteNummern.sorted().compactMap { nr -> (nummer: Int, klartext: String)? in
            guard let eintrag = ZusatzstoffTabelle.hauskonvention[nr] else { return nil }
            return (nummer: nr, klartext: eintrag.klartext)
        }

        return AushangMatrix(betrieb: betrieb, anschrift: anschrift, stand: stand,
                             zeilen: zeilen, legendeAllergene: legendeA, legendeZusatz: legendeZ)
    }

    static let alleCodes = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N"]

    /// Der Hinweis unten auf dem Blatt. Der Spurenhinweis ist freiwillig
    /// (Art. 36 LMIV) und ersetzt NIE eine Pflichtangabe — deshalb steht
    /// hier ausdruecklich, dass die Kreuze die verwendeten Zutaten meinen.
    static let fusshinweis =
        "Die Angaben beziehen sich auf die von uns verwendeten Zutaten und Rezepturen "
        + "(Art. 21 LMIV, § 4 LMIDV). Trotz sorgfältiger Herstellung können Spuren anderer "
        + "Allergene durch gemeinsame Arbeitsbereiche nicht völlig ausgeschlossen werden; "
        + "dieser Hinweis ersetzt keine Angabe. Zu einzelnen Gerichten gibt das Küchenteam "
        + "Auskunft — die vollständige Aufzeichnung je Gericht liegt vor."
}
