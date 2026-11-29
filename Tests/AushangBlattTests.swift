//
//  AushangBlattTests.swift
//  Das Blatt, das in der Kueche haengt — 29.11.2026.
//
//  Die wichtigsten Tests hier sind die, in denen KEIN Blatt entsteht.
//  Ein Exporter, der im Zweifel druckt, ist gefaehrlicher als keiner.
//

import XCTest
@testable import iMOPS_Gastro_Grid

final class AushangBlattTests: XCTestCase {

    // MARK: Bausteine

    private func zeile(_ name: String, codes: [String], belegt: Bool = true,
                       zusatz: [Int] = [], unklar: [String] = []) -> AufrollZeile {
        AufrollZeile(
            zutat: AufrollZutat(name: name, menge: "100", einheit: "g"),
            befund: belegt ? .erkannt(produktID: "P-\(name)", produktName: name, weg: .nameIdentisch)
                           : .offen,
            allergenStand: belegt ? .deklariert(codes) : .unbekannt,
            zusatzstoffNummern: zusatz,
            unklareZusatzstoffe: unklar)
    }

    private func ergebnis(_ zeilen: [AufrollZeile], allergene: [String],
                          zusatz: [Int] = []) -> AufrollErgebnis {
        AufrollErgebnis(rezeptID: "R1", rezeptName: "Testgericht",
                        allergene: allergene, zusatzstoffNummern: zusatz, zeilen: zeilen)
    }

    private var kopf: AushangKopf {
        AushangKopf(betrieb: "Testküche", anschrift: "Musterweg 1",
                    gericht: "Testgericht", rezeptfassung: "R1",
                    stand: "2026-11-29", geprueftVon: "A. Pelczer", geprueftAm: "2026-11-29")
    }

    // MARK: Die Sperre — hier entsteht KEIN Blatt

    func testOffeneZutatSperrtDasBlatt() {
        let e = ergebnis([zeile("Butter", codes: ["G"]),
                          zeile("Hausfond", codes: [], belegt: false)],
                         allergene: ["G"])
        guard case .gesperrt(let grund) = AushangBauer.baue(ergebnis: e, kopf: kopf) else {
            return XCTFail("Bei einer offenen Zutat darf KEIN Blatt entstehen")
        }
        XCTAssertTrue(grund.contains("UNVOLLSTÄNDIG"), "Der Befundsatz des Aufrollers muss durchgereicht werden")
    }

    func testLeeresRezeptSperrt() {
        let e = ergebnis([], allergene: [])
        guard case .gesperrt = AushangBauer.baue(ergebnis: e, kopf: kopf) else {
            return XCTFail("Ein Rezept ohne Zutaten ist keine Aufzeichnung")
        }
    }

    /// § 4 Abs. 4 LMIDV: die Aufzeichnung braucht einen Verantwortlichen.
    func testOhneUnterschriftKeinBlatt() {
        var k = kopf
        k.geprueftVon = "   "
        let e = ergebnis([zeile("Butter", codes: ["G"])], allergene: ["G"])
        guard case .gesperrt(let grund) = AushangBauer.baue(ergebnis: e, kopf: k) else {
            return XCTFail("Ohne Abzeichnung darf nichts gedruckt werden")
        }
        XCTAssertTrue(grund.contains("ABGEZEICHNET"))
    }

    // MARK: Anhang II — die konkrete Art

    func testGetreideartKommtAusDemZutatennamen() {
        let e = ergebnis([zeile("Weizenmehl Type 405", codes: ["A"])], allergene: ["A"])
        let blatt = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil
        XCTAssertEqual(blatt?.allergene.first?.text,
                       "Glutenhaltiges Getreide und daraus hergestellte Erzeugnisse — Weizen")
    }

    func testMehrereGetreideWerdenAlleGenannt() {
        let e = ergebnis([zeile("Weizenmehl", codes: ["A"]), zeile("Roggenschrot", codes: ["A"])],
                         allergene: ["A"])
        let text = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil?.allergene.first?.text
        XCTAssertTrue(text?.contains("Roggen, Weizen") == true, "bekommen: \(text ?? "nil")")
    }

    func testSchalenfruchtartWirdGenannt() {
        let e = ergebnis([zeile("Haselnüsse geröstet", codes: ["H"])], allergene: ["H"])
        let text = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil?.allergene.first?.text
        XCTAssertTrue(text?.contains("Haselnuss") == true, "bekommen: \(text ?? "nil")")
    }

    /// Der wichtigste Fall: lieber kein Blatt als "Glutenhaltiges Getreide" ohne Art.
    func testUnbekannteGetreideartSperrtStattZuVerallgemeinern() {
        let e = ergebnis([zeile("Backmischung hell", codes: ["A"])], allergene: ["A"])
        guard case .gesperrt(let grund) = AushangBauer.baue(ergebnis: e, kopf: kopf) else {
            return XCTFail("Ohne konkrete Getreideart darf nicht gedruckt werden")
        }
        XCTAssertTrue(grund.contains("Weizen, Roggen"), "Der Satz muss sagen, was gebraucht wird")
    }

    func testCodesOhneArtpflichtBrauchenKeineArt() {
        let e = ergebnis([zeile("Vollmilch", codes: ["G"]), zeile("Knollensellerie", codes: ["I"])],
                         allergene: ["G", "I"])
        let blatt = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil
        XCTAssertEqual(blatt?.allergene.count, 2)
        XCTAssertEqual(blatt?.allergene.first?.text,
                       "Milch und daraus gewonnene Erzeugnisse (einschließlich Laktose)")
    }

    // MARK: Kennzahl 5 — der Scharnierfall

    func testGeschwefeltBringtAllergenLMit() {
        let e = ergebnis([zeile("Trockenaprikosen", codes: [], zusatz: [5])],
                         allergene: [], zusatz: [5])
        let blatt = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil
        XCTAssertEqual(blatt?.allergene.map(\.code), ["L"],
                       "„geschwefelt\" ist Zusatzstoff UND Allergen L — L darf nicht fehlen")
        XCTAssertEqual(blatt?.allergene.first?.ausSchwefelung, true)
        XCTAssertEqual(blatt?.zusatzstoffe, ["geschwefelt"])
    }

    func testSchonGerechnetesLWirdNichtDoppelt() {
        let e = ergebnis([zeile("Trockenaprikosen", codes: ["L"], zusatz: [5])],
                         allergene: ["L"], zusatz: [5])
        let blatt = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil
        XCTAssertEqual(blatt?.allergene.map(\.code), ["L"])
        XCTAssertEqual(blatt?.allergene.first?.ausSchwefelung, false,
                       "Das L kam hier aus der Zutatenrechnung, nicht aus der Schwefelung")
    }

    // MARK: Zusatzstoffe — Klartext, nie Nummer, nie E-Nummer

    func testZusatzstoffeStehenImKlartext() {
        let e = ergebnis([zeile("Kochschinken", codes: [], zusatz: [8, 11])],
                         allergene: [], zusatz: [8, 11])
        let blatt = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil
        XCTAssertEqual(blatt?.zusatzstoffe, ["mit Phosphat", "mit Nitritpökelsalz"],
                       "Der Wortlaut des § 5 LMZDV steht so auf dem Gästeblatt — mit Umlaut")
        for text in blatt?.zusatzstoffe ?? [] {
            XCTAssertFalse(text.contains("E "), "keine E-Nummern auf dem Blatt")
            XCTAssertFalse(text.range(of: "^[0-9]+$", options: .regularExpression) != nil,
                           "keine nackte Kennzahl auf dem Blatt")
        }
    }

    func testUnlesbaresVerschwindetNichtSondernWirdHinweis() {
        let e = ergebnis([zeile("Fertigsauce", codes: ["G"], unklar: ["E450i?"])],
                         allergene: ["G"])
        let blatt = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil
        XCTAssertEqual(blatt?.weitereHinweise, ["E450i?"])
    }

    // MARK: Das Blatt selbst

    func testBlattTraegtKopfUndZutaten() {
        let e = ergebnis([zeile("Butter", codes: ["G"]), zeile("Knollensellerie", codes: ["I"])],
                         allergene: ["G", "I"])
        let blatt = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil
        XCTAssertEqual(blatt?.kopf.geprueftVon, "A. Pelczer")
        XCTAssertEqual(blatt?.zutaten.count, 2)
        XCTAssertEqual(blatt?.zutaten.first?.codes, ["G"])
        XCTAssertTrue(blatt?.hatAllergene == true)
    }

    func testGerichtOhneAllergeneBekommtEinBlatt() {
        let e = ergebnis([zeile("Kartoffel", codes: [])], allergene: [])
        let blatt = AushangBauer.baue(ergebnis: e, kopf: kopf).blattOderNil
        XCTAssertNotNil(blatt, "„keines der 14\" ist eine Aussage und darf gedruckt werden")
        XCTAssertEqual(blatt?.hatAllergene, false)
    }

    // MARK: Betrieb und Fingerabdruck

    func testOhneBetriebsanschriftKeinBlatt() {
        var k = kopf
        k.anschrift = ""
        let e = ergebnis([zeile("Butter", codes: ["G"])], allergene: ["G"])
        guard case .gesperrt(let grund) = AushangBauer.baue(ergebnis: e, kopf: k) else {
            return XCTFail("Art. 8 LMIV: ohne verantwortlichen Betrieb kein Blatt")
        }
        XCTAssertTrue(grund.contains("BETRIEB FEHLT"))
    }

    /// Eine Unterschrift gilt fuer DAS Ergebnis, das jemand gelesen hat.
    func testFingerabdruckAendertSichWennEineZutatDazukommt() {
        let vorher = ergebnis([zeile("Butter", codes: ["G"])], allergene: ["G"])
        let nachher = ergebnis([zeile("Butter", codes: ["G"]), zeile("Knollensellerie", codes: ["I"])],
                               allergene: ["G", "I"])
        XCTAssertNotEqual(AushangBauer.fingerabdruck(ergebnis: vorher),
                          AushangBauer.fingerabdruck(ergebnis: nachher),
                          "Sonst traegt irgendwann jemand ein Blatt, das er nie gesehen hat")
    }

    func testFingerabdruckIstUnabhaengigVonDerReihenfolge() {
        let a = ergebnis([zeile("Butter", codes: ["G"]), zeile("Sellerie", codes: ["I"])],
                         allergene: ["G", "I"])
        let b = ergebnis([zeile("Sellerie", codes: ["I"]), zeile("Butter", codes: ["G"])],
                         allergene: ["G", "I"])
        XCTAssertEqual(AushangBauer.fingerabdruck(ergebnis: a),
                       AushangBauer.fingerabdruck(ergebnis: b),
                       "Umsortieren ist keine inhaltliche Aenderung")
    }

    // MARK: Arterkennung einzeln

    func testArterkennungIstDiakritikfest() {
        XCTAssertEqual(ArtErkennung.arten(code: "H", zutatennamen: ["HASELNÜSSE"]), ["Haselnuss"])
        XCTAssertEqual(ArtErkennung.arten(code: "A", zutatennamen: ["Grünkernschrot"]), ["Dinkel"])
    }

    func testArterkennungGreiftNurBeiAundH() {
        XCTAssertEqual(ArtErkennung.arten(code: "G", zutatennamen: ["Weizenmehl"]), [])
    }
}

// MARK: - Die Unterschrift haengt am Zustand

@available(iOS 17.0, *)
final class AbzeichnenTests: XCTestCase {

    private let brain = TheBrain.shared

    override func setUp() {
        super.setUp()
        brain.killTree(prefix: "^PRODUKT.TESTABZ")
        brain.killTree(prefix: "^ZUTAT.TESTABZ")
        brain.killTree(prefix: "^AUFROLL.TESTABZ")
    }

    private func stamm(_ id: String, _ name: String, _ allergene: String) {
        brain.set("^PRODUKT.\(id).name", name)
        brain.set("^PRODUKT.\(id).allergene", allergene)
    }

    func testOhneVollstaendigkeitKeineUnterschrift() {
        stamm("TESTABZ-R", "Testgericht", "")
        stamm("TESTABZ-Z1", "Testbutter", "G")
        brain.set("^ZUTAT.TESTABZ-R.00.name", "Testbutter")
        brain.set("^ZUTAT.TESTABZ-R.01.name", "Gibtsnicht-Fond")

        XCTAssertFalse(AllergenAufrollBruecke.zeichneAb(rezeptID: "TESTABZ-R", von: "Prüfer"),
                       "Ein Ergebnis mit Lücke darf nicht abgezeichnet werden")
        XCTAssertNil(brain.get("^AUFROLL.TESTABZ-R.GEPRUEFT_VON") as String?)
    }

    func testVollstaendigesErgebnisKannAbgezeichnetWerden() {
        stamm("TESTABZ-R2", "Testgericht 2", "")
        stamm("TESTABZ-Z2", "Testbutter2", "G")
        brain.set("^ZUTAT.TESTABZ-R2.00.name", "Testbutter2")

        XCTAssertTrue(AllergenAufrollBruecke.zeichneAb(rezeptID: "TESTABZ-R2", von: "Prüfer"))
        XCTAssertEqual(brain.get("^AUFROLL.TESTABZ-R2.GEPRUEFT_VON") as String?, "Prüfer")

        let e = try? XCTUnwrap(AllergenAufrollBruecke.rolleAuf(rezeptID: "TESTABZ-R2", schreiben: false))
        let u = e.flatMap { AllergenAufrollBruecke.unterschrift(rezeptID: "TESTABZ-R2", zu: $0) }
        XCTAssertEqual(u?.istHinfaellig, false)
    }

    func testEineNeueZutatMachtDieUnterschriftHinfaellig() {
        stamm("TESTABZ-R3", "Testgericht 3", "")
        stamm("TESTABZ-Z3", "Testbutter3", "G")
        stamm("TESTABZ-Z4", "Testsellerie", "I")
        brain.set("^ZUTAT.TESTABZ-R3.00.name", "Testbutter3")
        XCTAssertTrue(AllergenAufrollBruecke.zeichneAb(rezeptID: "TESTABZ-R3", von: "Prüfer"))

        brain.set("^ZUTAT.TESTABZ-R3.01.name", "Testsellerie")
        let e = AllergenAufrollBruecke.rolleAuf(rezeptID: "TESTABZ-R3", schreiben: false)
        let u = e.flatMap { AllergenAufrollBruecke.unterschrift(rezeptID: "TESTABZ-R3", zu: $0) }
        XCTAssertEqual(u?.istHinfaellig, true,
                       "Wer unterschrieben hat, hat diese Zutat nie gesehen")
    }
}
