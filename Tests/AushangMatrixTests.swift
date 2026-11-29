//
//  AushangMatrixTests.swift
//  Die Menü-Matrix — 29.11.2026.
//
//  Der Kern dieser Tests: ein Gedankenstrich darf nie bedeuten
//  "haben wir nie geprüft".
//

import XCTest
@testable import iMOPS_Gastro_Grid

final class AushangMatrixTests: XCTestCase {

    private func zeile(_ n: String, _ c: [String], belegt: Bool = true,
                       zusatz: [Int] = []) -> AufrollZeile {
        AufrollZeile(
            zutat: AufrollZutat(name: n, menge: "100", einheit: "g"),
            befund: belegt ? .erkannt(produktID: "P", produktName: n, weg: .nameIdentisch) : .offen,
            allergenStand: belegt ? .deklariert(c) : .unbekannt,
            zusatzstoffNummern: zusatz, unklareZusatzstoffe: [])
    }

    private func gericht(_ id: String, _ name: String, zeilen: [AufrollZeile],
                         allergene: [String], zusatz: [Int] = [],
                         abgezeichnet: String? = "Küchenleitung") -> AushangMatrixBauer.Eingang {
        AushangMatrixBauer.Eingang(
            ergebnis: AufrollErgebnis(rezeptID: id, rezeptName: name, allergene: allergene,
                                      zusatzstoffNummern: zusatz, zeilen: zeilen),
            abgezeichnetVon: abgezeichnet)
    }

    private func baue(_ g: [AushangMatrixBauer.Eingang]) -> AushangMatrix {
        AushangMatrixBauer.baue(gerichte: g, betrieb: "Testküche",
                                anschrift: "Musterweg 1", stand: "29.11.2026")
    }

    // MARK: Der Strich darf nicht luegen

    func testUnvollstaendigesGerichtStehtInPruefungStattMitStrichen() {
        let m = baue([gericht("R1", "Caesar Salad",
                              zeilen: [zeile("Hausdressing", [], belegt: false)],
                              allergene: [])])
        let z = m.zeilen[0]
        XCTAssertTrue(z.inPruefung)
        XCTAssertTrue(z.codes.isEmpty)
        XCTAssertFalse(z.enthaelt("A"), "Ein Gericht in Prüfung behauptet gar nichts")
        XCTAssertTrue(z.grund?.contains("UNVOLLSTÄNDIG") == true)
        XCTAssertEqual(m.anzahlInPruefung, 1)
    }

    func testNichtAbgezeichnetesGerichtStehtEbenfallsInPruefung() {
        let m = baue([gericht("R1", "Rinderroulade", zeilen: [zeile("Butter", ["G"])],
                              allergene: ["G"], abgezeichnet: nil)])
        XCTAssertTrue(m.zeilen[0].inPruefung)
        XCTAssertTrue(m.zeilen[0].grund?.contains("abgezeichnet") == true)
    }

    func testLeereUnterschriftZaehltNicht() {
        let m = baue([gericht("R1", "Rinderroulade", zeilen: [zeile("Butter", ["G"])],
                              allergene: ["G"], abgezeichnet: "   ")])
        XCTAssertTrue(m.zeilen[0].inPruefung)
    }

    // MARK: Eine geprüfte Zeile

    func testGeprueftesGerichtBekommtKreuze() {
        let m = baue([gericht("R1", "Rahmsauce",
                              zeilen: [zeile("Butter", ["G"]), zeile("Knollensellerie", ["I"])],
                              allergene: ["G", "I"])])
        let z = m.zeilen[0]
        XCTAssertFalse(z.inPruefung)
        XCTAssertTrue(z.enthaelt("G"))
        XCTAssertTrue(z.enthaelt("I"))
        XCTAssertFalse(z.enthaelt("A"))
        XCTAssertEqual(z.nummer, "01")
    }

    func testNummerierungLaeuftDurch() {
        let m = baue([gericht("R1", "Eins", zeilen: [zeile("Butter", ["G"])], allergene: ["G"]),
                      gericht("R2", "Zwei", zeilen: [zeile("Butter", ["G"])], allergene: ["G"])])
        XCTAssertEqual(m.zeilen.map(\.nummer), ["01", "02"])
    }

    // MARK: Anhang II — die Art passt in kein Kreuz

    func testArtStehtAlsFussnote() {
        let m = baue([gericht("R1", "Käsespätzle",
                              zeilen: [zeile("Weizenmehl", ["A"]), zeile("Bergkäse", ["G"])],
                              allergene: ["A", "G"])])
        XCTAssertEqual(m.zeilen[0].artFussnoten, ["A: Weizen"])
        XCTAssertTrue(m.zeilen[0].enthaelt("A"))
    }

    func testOhneErkennbareArtGehtDasGerichtInPruefung() {
        let m = baue([gericht("R1", "Backwerk",
                              zeilen: [zeile("Backmischung hell", ["A"])], allergene: ["A"])])
        XCTAssertTrue(m.zeilen[0].inPruefung,
                      "Lieber in Prüfung als ein Kreuz ohne die vom Gesetz verlangte Art")
        XCTAssertFalse(m.zeilen[0].enthaelt("A"))
    }

    // MARK: Kennzahl 5 — dieselbe Regel wie beim Einzelblatt

    func testGeschwefeltBringtLAuchInDerMatrix() {
        let m = baue([gericht("R1", "Trockenobst-Riegel",
                              zeilen: [zeile("Trockenaprikosen", [], zusatz: [5])],
                              allergene: [], zusatz: [5])])
        XCTAssertTrue(m.zeilen[0].enthaelt("L"))
    }

    // MARK: Die Legende wird gedruckt, nicht getippt

    func testLegendeZeigtNurBenutzteKennzahlenUndKommtAusDerTabelle() {
        let m = baue([gericht("R1", "Kochschinken", zeilen: [zeile("Schinken", ["G"], zusatz: [8, 11])],
                              allergene: ["G"], zusatz: [8, 11])])
        XCTAssertEqual(m.legendeZusatz.map(\.nummer), [8, 11])
        XCTAssertEqual(m.legendeZusatz.map(\.klartext), ["mit Phosphat", "mit Nitritpökelsalz"])
    }

    func testLegendeEinesGerichtsInPruefungBleibtLeer() {
        let m = baue([gericht("R1", "Unfertig",
                              zeilen: [zeile("Irgendwas", [], belegt: false, zusatz: [8])],
                              allergene: [], zusatz: [8])])
        XCTAssertTrue(m.legendeZusatz.isEmpty,
                      "Was nicht auf dem Blatt steht, gehört auch nicht in die Legende")
    }

    func testAllergenlegendeHatAlleVierzehnImVollenWortlaut() {
        let m = baue([])
        XCTAssertEqual(m.legendeAllergene.count, 14)
        XCTAssertEqual(m.legendeAllergene.first?.code, "A")
        XCTAssertEqual(m.legendeAllergene.last?.code, "N")
        XCTAssertTrue(m.legendeAllergene[6].text.contains("Milch"))
    }

    // MARK: Der Fusshinweis

    func testSpurenhinweisErsetztKeineAngabe() {
        XCTAssertTrue(AushangMatrixBauer.fusshinweis.contains("ersetzt keine Angabe"),
                      "Art. 36 LMIV: der Spurenhinweis ist freiwillig und ersetzt nie eine Pflichtangabe")
    }
}
