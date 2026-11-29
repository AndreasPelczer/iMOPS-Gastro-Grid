//
//  RezeptStoreTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Tests fuer das SCHREIBEN von Rezepten (28.11.2026).
//  Vorher konnte die App Zutatenzeilen nur lesen.
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class RezeptStoreTests: XCTestCase {

    let brain = TheBrain.shared
    var store: RezeptStore!

    override func setUp() {
        super.setUp()
        brain.killTree(prefix: "^PRODUKT", audit: false)
        brain.killTree(prefix: "^ZUTAT", audit: false)
        brain.killTree(prefix: "^ZUTATMAP", audit: false)
        brain.killTree(prefix: "^ALLERGEN", audit: false)
        store = RezeptStore()

        // kleiner Zutaten-Stamm
        for (id, name, allergene) in [
            ("K-MEHL", "Weizenmehl", "A"),
            ("K-BUTTER", "Butter", "G"),
            ("K-MILCH", "Vollmilch", "G"),
            ("K-KART", "Kartoffel", "Keine"),
        ] {
            brain.set("^PRODUKT.\(id).name", name, audit: false)
            brain.set("^PRODUKT.\(id).allergene", allergene, audit: false)
            brain.set("^PRODUKT.\(id).kategorie", "Zutat", audit: false)
        }
    }

    override func tearDown() {
        brain.killTree(prefix: "^PRODUKT", audit: false)
        brain.killTree(prefix: "^ZUTAT", audit: false)
        brain.killTree(prefix: "^ZUTATMAP", audit: false)
        brain.killTree(prefix: "^ALLERGEN", audit: false)
        super.tearDown()
    }

    // MARK: - Anlegen

    func testNeuesRezeptHatKeineGetippteAngabe() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Béchamel"))
        XCTAssertTrue(id.hasPrefix("R-"))
        XCTAssertEqual(brain.get("^PRODUKT.\(id).name"), "Béchamel")
        XCTAssertEqual(brain.get("^PRODUKT.\(id).allergene"), "",
                       "ein neues Rezept darf keine Allergene behaupten")
    }

    func testLeererNameWirdAbgelehnt() {
        XCTAssertNil(store.neuesRezept(name: "   "))
        XCTAssertNil(store.zutatAnhaengen(rezeptID: "R-X", name: ""))
    }

    // MARK: - Zeilen schreiben

    func testZutatenWerdenDurchgezaehlt() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Teig"))
        XCTAssertEqual(store.zutatAnhaengen(rezeptID: id, name: "Weizenmehl", menge: "500", einheit: "g"), "00")
        XCTAssertEqual(store.zutatAnhaengen(rezeptID: id, name: "Butter", menge: "250", einheit: "g"), "01")
        XCTAssertEqual(store.zutatAnhaengen(rezeptID: id, name: "Vollmilch", menge: "0,5", einheit: "l"), "02")

        let zeilen = store.zeilen(rezeptID: id)
        XCTAssertEqual(zeilen.map(\.name), ["Weizenmehl", "Butter", "Vollmilch"])
        XCTAssertEqual(zeilen.first?.menge, "500")
        XCTAssertEqual(zeilen.first?.einheit, "g")
    }

    func testAendernUndLoeschen() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Sauce"))
        store.zutatAnhaengen(rezeptID: id, name: "Butter", menge: "100", einheit: "g")
        store.zutatAendern(rezeptID: id, index: "00", name: "Butter", menge: "150", einheit: "g")
        XCTAssertEqual(store.zeilen(rezeptID: id).first?.menge, "150")

        store.zutatLoeschen(rezeptID: id, index: "00")
        XCTAssertTrue(store.zeilen(rezeptID: id).isEmpty)
    }

    /// Indizes werden nach dem Loeschen NICHT nachgezogen — sonst wuerden
    /// Schluessel umgeschrieben, die schon im Journal stehen.
    func testIndexWirdNichtWiederverwendet() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Lücken"))
        store.zutatAnhaengen(rezeptID: id, name: "Weizenmehl")
        store.zutatAnhaengen(rezeptID: id, name: "Butter")
        store.zutatLoeschen(rezeptID: id, index: "00")

        XCTAssertEqual(store.zutatAnhaengen(rezeptID: id, name: "Vollmilch"), "02")
        XCTAssertEqual(store.zeilen(rezeptID: id).map(\.name), ["Butter", "Vollmilch"])
    }

    // MARK: - Das Ziel: schreiben und sofort gerechnet bekommen

    func testGeschriebenesRezeptWirdSofortGerechnet() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Béchamel"))
        store.zutatAnhaengen(rezeptID: id, name: "Weizenmehl", menge: "50", einheit: "g")
        store.zutatAnhaengen(rezeptID: id, name: "Butter", menge: "50", einheit: "g")
        store.zutatAnhaengen(rezeptID: id, name: "Vollmilch", menge: "500", einheit: "ml")

        let e = try XCTUnwrap(store.ergebnis(rezeptID: id))
        XCTAssertEqual(e.allergene, ["A", "G"])
        XCTAssertTrue(e.istVollstaendig)
    }

    func testUnbekannteZutatSperrt() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Rahmsauce"))
        store.zutatAnhaengen(rezeptID: id, name: "Butter")
        store.zutatAnhaengen(rezeptID: id, name: "Rinderfond")

        let e = try XCTUnwrap(store.ergebnis(rezeptID: id))
        XCTAssertFalse(e.istVollstaendig)
        XCTAssertEqual(e.offeneZutaten, ["Rinderfond"])
    }

    // MARK: - Uebersicht

    func testRefreshZeigtNurRezepteMitZutaten() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Mit Zutaten"))
        store.zutatAnhaengen(rezeptID: id, name: "Kartoffel")
        store.neuesRezept(name: "Ohne Zutaten")

        store.refresh()
        XCTAssertEqual(store.rezepte.map(\.name), ["Mit Zutaten"])
        XCTAssertEqual(store.rezepte.first?.anzahlZeilen, 1)
        XCTAssertTrue(store.rezepte.first?.istVollstaendig == true)
    }

    func testAbgleichMitHandlisteErscheintInDerUebersicht() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Kartoffelpuffer"))
        store.zutatAnhaengen(rezeptID: id, name: "Kartoffel")
        store.zutatAnhaengen(rezeptID: id, name: "Weizenmehl")

        // Handliste behauptet zusaetzlich G
        brain.set("^ALLERGEN.REZEPT.H1.NAME", "Kartoffelpuffer", audit: false)
        brain.set("^ALLERGEN.REZEPT.H1.ENTHAELT", "A,G", audit: false)

        store.refresh()
        let z = try XCTUnwrap(store.rezepte.first)
        XCTAssertEqual(z.ergebnis?.allergene, ["A"])
        XCTAssertEqual(z.abgleich?.nurGetippt, ["G"], "die Differenz muss sichtbar werden")
        XCTAssertFalse(z.abgleich?.stimmig == true)
    }

    // MARK: - Zuordnen

    func testKandidatenUndBestaetigen() throws {
        let id = try XCTUnwrap(store.neuesRezept(name: "Bratkartoffeln"))
        store.zutatAnhaengen(rezeptID: id, name: "Butter zum Braten")

        let k = store.kandidaten(fuer: "Butter zum Braten")
        XCTAssertEqual(k.map(\.name), ["Butter"])

        // Vorher: Vorschlag, also unvollstaendig
        XCTAssertFalse(try XCTUnwrap(store.ergebnis(rezeptID: id)).istVollstaendig)

        store.bestaetige(zutatName: "Butter zum Braten", produktID: "K-BUTTER")

        let e = try XCTUnwrap(store.ergebnis(rezeptID: id))
        XCTAssertEqual(e.allergene, ["G"])
        XCTAssertTrue(e.istVollstaendig, "nach dem Bestaetigen muss es durchlaufen")
    }
}
