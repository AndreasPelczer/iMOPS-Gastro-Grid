//
//  EtikettLeserTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Tests fuer das Lesen von Zutatenverzeichnissen (28.11.2026).
//  Die Texte sind echte Etikettenformulierungen, keine erfundenen.
//

import XCTest
@testable import iMOPS_Gastro_Grid

final class EtikettLeserTests: XCTestCase {

    private var tabelle: AllergenTabelle!

    override func setUpWithError() throws {
        tabelle = try XCTUnwrap(AllergenTabelle.laden(),
                                "Allergen_Begriffe.json fehlt im Bundle")
    }

    private func codes(_ text: String) -> [String] {
        EtikettLeser.lies(text, tabelle: tabelle).codes
    }

    // MARK: - Die Tabelle selbst

    func testTabelleIstGueltig() {
        XCTAssertGreaterThan(tabelle.begriffe.count, 200)
        let gueltig = AllergenAufroller.gueltigeCodes
        for b in tabelle.begriffe {
            XCTAssertTrue(gueltig.contains(b.code), "ungueltiger Code '\(b.code)' bei \(b.wort)")
            XCTAssertEqual(b.wort, b.wort.lowercased(), "Begriffe gehoeren klein: \(b.wort)")
        }
        for a in tabelle.nicht {
            for c in a.codes {
                XCTAssertTrue(gueltig.contains(c), "ungueltiger Code '\(c)' in Ausnahme \(a.wort)")
            }
        }
        // Alle 14 sollten vertreten sein
        XCTAssertEqual(Set(tabelle.begriffe.map(\.code)), AllergenAufroller.gueltigeCodes)
    }

    // MARK: - Echte Etiketten

    func testHervorgehobeneBegriffeWerdenGefunden() {
        // Wortlaut einer echten Zutatenliste. Die Allergene stehen gross —
        // genau das verlangt Art. 21 Abs. 1 b LMIV.
        let b = EtikettLeser.lies(
            "Zucker, Palmöl, HASELNÜSSE 13 %, MAGERMILCHPULVER 8,7 %, fettarmer Kakao, "
            + "Emulgator Lecithine (Soja), Vanillin", tabelle: tabelle)
        XCTAssertEqual(b.codes, ["F", "G", "H"])
        XCTAssertTrue(b.hervorhebungBrauchbar)
        XCTAssertTrue(b.funde.contains { $0.code == "H" && $0.weg == .hervorgehoben })
        XCTAssertTrue(b.funde.contains { $0.code == "F" && $0.weg == .imText },
                      "Soja steht klein in Klammern — das ist der schwaechere Weg")
    }

    func testPanadeGibtWeizenUndEi() {
        XCTAssertEqual(codes("Schweinefleisch, Panade (WEIZENMEHL, HÜHNEREI, Wasser, Salz)"),
                       ["A", "C"])
    }

    func testSenfUndEigelbImDressing() {
        XCTAssertEqual(codes("Rapsöl, Wasser, Branntweinessig, SENFSAAT, EIGELB, Zucker"),
                       ["C", "J"])
    }

    func testGeschwefelteAprikosen() {
        XCTAssertEqual(codes("Aprikosen, Konservierungsstoff: Schwefeldioxid, geschwefelt"), ["L"])
    }

    // MARK: - Die Fallen

    /// Buchweizen ist glutenfrei. Kokosnuss und Muskatnuss sind keine
    /// Schalenfruechte im Sinne von Anhang II. Eisbergsalat ist kein Ei.
    func testFallenGebenNichts() {
        XCTAssertEqual(codes("Buchweizenmehl, Kokosnuss, Muskatnuss, Eisbergsalat, Kokosmilch"), [])
        XCTAssertEqual(codes("Buchweizen"), [])
        XCTAssertEqual(codes("Eisbergsalat"), [])
        XCTAssertEqual(codes("Milchsäure, Branntweinessig"), [])
    }

    /// Eine Ausnahme darf nur den EINEN Code sperren, nicht alle.
    /// Sojamilch ist kein G — aber sehr wohl F.
    func testAusnahmenSindCodeBezogen() {
        XCTAssertEqual(codes("Sojamilch"), ["F"], "kein G, aber F")
        XCTAssertEqual(codes("Mandelmilch"), ["H"], "kein G, aber H")
        XCTAssertEqual(codes("Hafermilch"), ["A"], "kein G, aber A")
        XCTAssertEqual(codes("Reismilch"), [], "weder G noch sonst was")
    }

    // MARK: - Wenn das Signal nichts taugt

    func testKomplettGrossGesetztesEtikett() {
        let b = EtikettLeser.lies(
            "ZUTATEN: WASSER, ZUCKER, WEIZENMEHL, SALZ, HEFE, PFLANZENÖL, AROMA", tabelle: tabelle)
        XCTAssertEqual(b.codes, ["A"], "ueber den Text gefunden, nicht ueber die Hervorhebung")
        XCTAssertFalse(b.hervorhebungBrauchbar)
        XCTAssertTrue(b.satz.contains("durchgehend gross"))
    }

    // MARK: - Was wir nicht wissen, sagen wir

    func testUnbekanntesHervorgehobenesWortWirdGemeldet() {
        let b = EtikettLeser.lies("Wasser, Zucker, QUINOAMEHL, Salz", tabelle: tabelle)
        XCTAssertEqual(b.codes, [])
        XCTAssertEqual(b.offeneHervorhebungen, ["QUINOAMEHL"],
                       "ein hervorgehobenes Wort ohne Zuordnung ist eine Frage, keine Stille")
    }

    func testNichtsGefundenHeisstNichtAllergenfrei() {
        let b = EtikettLeser.lies("Wasser, Zucker, Zitronensäure", tabelle: tabelle)
        XCTAssertTrue(b.codes.isEmpty)
        XCTAssertTrue(b.satz.contains("NICHT allergenfrei"),
                      "der Satz muss der Fehlanzeige widersprechen, nicht sie bestaetigen")
    }

    func testLeererTextStuerztNicht() {
        let b = EtikettLeser.lies("", tabelle: tabelle)
        XCTAssertTrue(b.codes.isEmpty)
        XCTAssertFalse(b.hervorhebungBrauchbar)
    }

    // MARK: - Dasselbe zweimal gelesen ergibt dasselbe

    func testDeterministisch() {
        let t = "WEIZENMEHL, Zucker, BUTTER, HASELNÜSSE, Salz"
        XCTAssertEqual(EtikettLeser.lies(t, tabelle: tabelle),
                       EtikettLeser.lies(t, tabelle: tabelle))
    }
}
