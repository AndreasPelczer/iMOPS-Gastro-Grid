//
//  AllergenAufrollerTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Tests fuer den Rezept-Allergen-Aufroller (28.11.2026).
//
//  Der Kern ist eine reine Funktion — diese Tests brauchen TheBrain NICHT.
//  Die Werte in den Tests sind die ECHTEN Formate aus Resources/Produkte.json:
//  Allergene als "Keine" oder "F, G", Zusatzstoffe als Kennzahlen "2,8".
//

import XCTest
@testable import iMOPS_Gastro_Grid

final class AllergenAufrollerTests: XCTestCase {

    // MARK: - Stammdaten fuer die Tests

    private var stamm: [AufrollStamm] {
        [
            AufrollStamm(id: "P01", name: "Weizenmehl",     allergene: "A"),
            AufrollStamm(id: "P02", name: "Eier",           allergene: "C"),
            AufrollStamm(id: "P03", name: "Butter",         allergene: "G"),
            AufrollStamm(id: "P04", name: "Kartoffeln",     allergene: "Keine"),
            AufrollStamm(id: "P05", name: "Sojasauce",      allergene: "F, G"),
            AufrollStamm(id: "P06", name: "Kochschinken",   allergene: "Keine", zusatzstoffe: "2,8"),
            AufrollStamm(id: "P07", name: "Petersilie",     allergene: ""),      // nie deklariert
            AufrollStamm(id: "P08", name: "Eisbergsalat",   allergene: "Keine"),
        ]
    }

    // MARK: - Die Codes duerfen nie auseinanderlaufen

    func testCodesDeckenSichMitAllergenEnum() {
        let ausEnum = Set(Allergen.allCases.map(\.rawValue))
        XCTAssertEqual(ausEnum, AllergenAufroller.gueltigeCodes,
                       "Allergen.swift und AllergenAufroller.gueltigeCodes sind auseinandergelaufen")
        XCTAssertEqual(AllergenAufroller.gueltigeCodes.count, 14)
    }

    // MARK: - Stammdaten-Felder lesen

    func testLeerIstNichtKeine() {
        // Das ist der Kern der ganzen Sache: ein leeres Feld heisst NICHT
        // "frei von Allergenen", es heisst "wurde nie deklariert".
        XCTAssertEqual(AllergenAufroller.allergenStand(aus: ""), .unbekannt)
        XCTAssertEqual(AllergenAufroller.allergenStand(aus: "   "), .unbekannt)
        XCTAssertEqual(AllergenAufroller.allergenStand(aus: "Keine"), .keine)
        XCTAssertEqual(AllergenAufroller.allergenStand(aus: "keine"), .keine)
    }

    func testCodesMitLeerzeichenUndKomma() {
        // Echtes Format aus Produkte.json
        XCTAssertEqual(AllergenAufroller.allergenStand(aus: "F, G"), .deklariert(["F", "G"]))
        XCTAssertEqual(AllergenAufroller.allergenStand(aus: "a;c/g"), .deklariert(["A", "C", "G"]))
        XCTAssertEqual(AllergenAufroller.allergenStand(aus: "A A C"), .deklariert(["A", "C"]))
    }

    func testUnlesbaresWirdGemeldetNichtVerschluckt() {
        guard case .unklar(let text) = AllergenAufroller.allergenStand(aus: "A, Z, Gluten?") else {
            return XCTFail("Unlesbares muss als .unklar zurueckkommen, nicht stillschweigend fallen")
        }
        XCTAssertTrue(text.contains("Z"))
    }

    func testZusatzstoffKennzahlen() {
        let z = AllergenAufroller.zusatzstoffNummern(aus: "2,8")
        XCTAssertEqual(z.nummern, [2, 8])
        XCTAssertTrue(z.unklar.isEmpty)

        let unklar = AllergenAufroller.zusatzstoffNummern(aus: "2, 99")
        XCTAssertEqual(unklar.nummern, [2])
        XCTAssertEqual(unklar.unklar, ["99"])
    }

    func testKennzahlenWerdenZuKlartext() {
        // § 5 Abs. 1 LMZDV verlangt den Wortlaut, nicht die Nummer.
        XCTAssertEqual(ZusatzstoffTabelle.hauskonvention[2]?.klartext, "mit Konservierungsstoff")
        XCTAssertEqual(ZusatzstoffTabelle.hauskonvention[8]?.klartext, "mit Phosphat")
        XCTAssertEqual(ZusatzstoffTabelle.hauskonvention[8]?.fundstelle, "§ 5 Abs. 1 Nr. 8 LMZDV")
    }

    // MARK: - Namen zuordnen

    func testNamenNormalisierung() {
        XCTAssertEqual(ZutatName.normalisiert("  Creme fraiche "), "creme fraiche")
        XCTAssertEqual(ZutatName.normalisiert("Crème Fraîche"), "creme fraiche")
        XCTAssertEqual(ZutatName.normalisiert("Weizenmehl, Typ 405"), "weizenmehl typ 405")
    }

    func testSchluesselHatKeineLeerzeichen() {
        // TheBrain lehnt Pfade mit Leerzeichen ab (KernelValidator, HACCP-R01)
        let s = ZutatName.schluessel("Creme fraiche")
        XCTAssertEqual(s, "creme_fraiche")
        XCTAssertFalse(s.contains(" "))
    }

    func testEiTrifftNichtEisbergsalat() {
        // Die klassische Falle der Teilstring-Suche.
        let befund = AllergenAufroller.zuordne(
            zutat: AufrollZutat(name: "Eisbergsalat"), stammdaten: stamm)
        guard case .erkannt(let id, _, let weg) = befund else {
            return XCTFail("Eisbergsalat muss sauber auf P08 treffen, Befund: \(befund)")
        }
        XCTAssertEqual(id, "P08")
        XCTAssertEqual(weg, .nameIdentisch)
    }

    func testVorschlagIstKeinTreffer() {
        // "Butter" steckt in "Butterschmalz" — das ist ein Vorschlag, kein Treffer,
        // denn Butterschmalz ist milchfrei genug, dass nur ein Mensch das entscheiden darf.
        let befund = AllergenAufroller.zuordne(
            zutat: AufrollZutat(name: "Butter zum Braten"), stammdaten: stamm)
        guard case .vorschlag(let id, _) = befund else {
            return XCTFail("Teiltreffer muss .vorschlag sein, war: \(befund)")
        }
        XCTAssertEqual(id, "P03")
    }

    func testOffenWennNichtsPasst() {
        XCTAssertEqual(
            AllergenAufroller.zuordne(zutat: AufrollZutat(name: "Rinderfond"), stammdaten: stamm),
            .offen)
    }

    func testBestaetigteZuordnungSchlaegtRaten() {
        let befund = AllergenAufroller.zuordne(
            zutat: AufrollZutat(name: "Butter zum Braten"),
            stammdaten: stamm,
            bestaetigt: ["butter zum braten": "P03"])
        guard case .erkannt(let id, _, let weg) = befund else {
            return XCTFail("Bestaetigte Zuordnung muss treffen, war: \(befund)")
        }
        XCTAssertEqual(id, "P03")
        XCTAssertEqual(weg, .bestaetigt)
    }

    // MARK: - Der Aufroller

    func testVollstaendigerAufrollLiefertVereinigung() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R01", rezeptName: "Kartoffelpuffer",
            zutaten: [
                AufrollZutat(name: "Kartoffeln", menge: "1000", einheit: "g"),
                AufrollZutat(name: "Eier", menge: "2", einheit: "Stk"),
                AufrollZutat(name: "Weizenmehl", menge: "80", einheit: "g"),
            ],
            stammdaten: stamm)

        XCTAssertEqual(e.allergene, ["A", "C"])
        XCTAssertTrue(e.istVollstaendig)
        XCTAssertTrue(e.offeneZutaten.isEmpty)
        XCTAssertTrue(e.befundSatz.contains("Vollstaendig"))
    }

    func testOffeneZutatMachtDasErgebnisUnvollstaendig() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R02", rezeptName: "Rahmsauce",
            zutaten: [
                AufrollZutat(name: "Butter"),
                AufrollZutat(name: "Rinderfond"),   // kein Stammsatz
            ],
            stammdaten: stamm)

        XCTAssertEqual(e.allergene, ["G"])
        XCTAssertFalse(e.istVollstaendig, "Eine Zutat ohne Stammsatz MUSS das Ergebnis sperren")
        XCTAssertEqual(e.offeneZutaten, ["Rinderfond"])
        XCTAssertTrue(e.befundSatz.contains("UNVOLLSTAENDIG"))
    }

    func testZutatOhneDeklarationSperrtEbenfalls() {
        // Petersilie ist zugeordnet, aber ihr Allergen-Feld ist leer.
        // Dann darf die App NICHT behaupten, das Gericht sei allergenfrei.
        let e = AllergenAufroller.rolle(
            rezeptID: "R03", rezeptName: "Petersilienkartoffeln",
            zutaten: [AufrollZutat(name: "Kartoffeln"), AufrollZutat(name: "Petersilie")],
            stammdaten: stamm)

        XCTAssertTrue(e.allergene.isEmpty)
        XCTAssertFalse(e.istVollstaendig)
        XCTAssertEqual(e.undeklarierteZutaten, ["Petersilie"])
    }

    func testVorschlagSperrtDasErgebnis() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R04", rezeptName: "Bratkartoffeln",
            zutaten: [AufrollZutat(name: "Kartoffeln"), AufrollZutat(name: "Butter zum Braten")],
            stammdaten: stamm)
        XCTAssertFalse(e.istVollstaendig, "Ein unbestaetigter Vorschlag ist kein Beleg")
        XCTAssertEqual(e.offeneZutaten, ["Butter zum Braten"])
    }

    func testKeinStandFuerNichtGefundeneZutat() {
        // Eine Zutat ohne Stammsatz hat keinen Allergen-Stand — und die Oberflaeche
        // darf ihr auch keinen andichten.
        let e = AllergenAufroller.rolle(
            rezeptID: "R12", rezeptName: "Rahmsauce",
            zutaten: [AufrollZutat(name: "Rinderfond"), AufrollZutat(name: "Butter")],
            stammdaten: stamm)
        XCTAssertNil(e.zeilen[0].standAnzeige, "nicht gefunden = keine Aussage")
        XCTAssertEqual(e.zeilen[1].standAnzeige, .deklariert(["G"]))
    }

    func testZusatzstoffeRollenMit() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R05", rezeptName: "Schinkennudeln",
            zutaten: [AufrollZutat(name: "Kochschinken"), AufrollZutat(name: "Weizenmehl")],
            stammdaten: stamm)

        XCTAssertEqual(e.zusatzstoffNummern, [2, 8])
        XCTAssertEqual(e.zusatzstoffKlartext, ["mit Konservierungsstoff", "mit Phosphat"])
        XCTAssertEqual(e.allergene, ["A"])
        XCTAssertTrue(e.istVollstaendig)
    }

    func testLeeresRezeptIstNichtVollstaendig() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R06", rezeptName: "Noch nichts", zutaten: [], stammdaten: stamm)
        XCTAssertFalse(e.istVollstaendig, "Ein Rezept ohne Zutaten belegt nichts")
        XCTAssertTrue(e.befundSatz.contains("Kein Rezept"))
    }

    func testSojasauceLiefertZweiCodes() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R07", rezeptName: "Marinade",
            zutaten: [AufrollZutat(name: "Sojasauce")], stammdaten: stamm)
        XCTAssertEqual(e.allergene, ["F", "G"])
    }

    func testErgebnisIstDeterministisch() {
        let zutaten = [AufrollZutat(name: "Eier"), AufrollZutat(name: "Butter"),
                       AufrollZutat(name: "Weizenmehl")]
        let a = AllergenAufroller.rolle(rezeptID: "R08", rezeptName: "Teig",
                                        zutaten: zutaten, stammdaten: stamm)
        let b = AllergenAufroller.rolle(rezeptID: "R08", rezeptName: "Teig",
                                        zutaten: zutaten.reversed(), stammdaten: stamm)
        XCTAssertEqual(a.allergene, b.allergene, "Reihenfolge der Zutaten darf nichts aendern")
        XCTAssertEqual(a.allergene, ["A", "C", "G"])
    }

    // MARK: - Abgleich mit der Handliste

    func testAbgleichFindetDieDifferenz() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R09", rezeptName: "Kartoffelpuffer",
            zutaten: [AufrollZutat(name: "Kartoffeln"), AufrollZutat(name: "Eier"),
                      AufrollZutat(name: "Weizenmehl")],
            stammdaten: stamm)

        // Handliste sagt A,C,G — gerechnet ist A,C. G steht in keiner Zutat.
        let ab = AllergenAufroller.abgleich(gerechnet: e, getippt: ["A", "C", "G"])
        XCTAssertEqual(ab.nurGetippt, ["G"])
        XCTAssertTrue(ab.nurGerechnet.isEmpty)
        XCTAssertFalse(ab.stimmig)
    }

    func testAbgleichFindetFehlendeHandliste() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R10", rezeptName: "Marinade",
            zutaten: [AufrollZutat(name: "Sojasauce")], stammdaten: stamm)
        let ab = AllergenAufroller.abgleich(gerechnet: e, getippt: ["F"])
        XCTAssertEqual(ab.nurGerechnet, ["G"], "Was aus den Zutaten kommt und in der Handliste fehlt")
    }

    func testAbgleichStimmig() {
        let e = AllergenAufroller.rolle(
            rezeptID: "R11", rezeptName: "Marinade",
            zutaten: [AufrollZutat(name: "Sojasauce")], stammdaten: stamm)
        XCTAssertTrue(AllergenAufroller.abgleich(gerechnet: e, getippt: ["g", "F"]).stimmig)
    }
}
