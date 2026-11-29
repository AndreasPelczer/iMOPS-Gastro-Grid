//
//  MengenRechnerTests.swift
//  Mengen auf eine andere Portionszahl hochrechnen — 29.11.2026.
//
//  Der Kern dieser Tests: aus "etwas Muskat" darf nie eine Zahl werden.
//  Alles andere ist Rechnen.
//

import XCTest
@testable import iMOPS_Gastro_Grid

final class MengenRechnerTests: XCTestCase {

    // MARK: Schreibweisen, die in der Kueche getippt werden

    func testEinheitenDieAndreasTippt() {
        XCTAssertEqual(Mengeneinheit.erkenne("g"), .gramm)
        XCTAssertEqual(Mengeneinheit.erkenne("kg"), .kilogramm)
        XCTAssertEqual(Mengeneinheit.erkenne("ml"), .milliliter)
        XCTAssertEqual(Mengeneinheit.erkenne("l"), .liter)
        XCTAssertEqual(Mengeneinheit.erkenne("Stück"), .stueck)
        XCTAssertEqual(Mengeneinheit.erkenne("Bund"), .bund)
    }

    func testSchlampigeSchreibweisenAuch() {
        XCTAssertEqual(Mengeneinheit.erkenne("Gramm"), .gramm)
        XCTAssertEqual(Mengeneinheit.erkenne("KG"), .kilogramm)
        XCTAssertEqual(Mengeneinheit.erkenne("Stk."), .stueck)
        XCTAssertEqual(Mengeneinheit.erkenne("stck"), .stueck)
        XCTAssertEqual(Mengeneinheit.erkenne("Liter"), .liter)
        XCTAssertEqual(Mengeneinheit.erkenne("Bd."), .bund)
    }

    func testEinkaufseinheitenGehoerenNichtInsRezept() {
        // Kiste, Karton und Sack sind Bestellgroessen. Im Rezept steht kg.
        XCTAssertNil(Mengeneinheit.erkenne("Kiste"))
        XCTAssertNil(Mengeneinheit.erkenne("Karton"))
        XCTAssertNil(Mengeneinheit.erkenne("Sack"))
    }

    // MARK: Zahlen lesen

    func testGanzeZahl() {
        XCTAssertEqual(MengenLeser.lies(menge: "100", einheit: "g").wert?.zahl, 100)
    }

    func testKommazahlMitKomma() {
        XCTAssertEqual(MengenLeser.lies(menge: "0,5", einheit: "l").wert?.zahl, 0.5)
    }

    func testBruch() {
        XCTAssertEqual(MengenLeser.lies(menge: "1/2", einheit: "Bund").wert?.zahl, 0.5)
    }

    func testGemischterBruch() {
        XCTAssertEqual(MengenLeser.lies(menge: "1 1/2", einheit: "kg").wert?.zahl, 1.5)
    }

    func testBruchzeichenAusDemKochbuch() {
        XCTAssertEqual(MengenLeser.lies(menge: "½", einheit: "l").wert?.zahl, 0.5)
        XCTAssertEqual(MengenLeser.lies(menge: "1½", einheit: "kg").wert?.zahl, 1.5)
    }

    func testEinheitStehtImMengenfeld() {
        // "100 g" im Mengenfeld, Einheitenfeld leer
        let b = MengenLeser.lies(menge: "100 g", einheit: "")
        XCTAssertEqual(b.wert?.zahl, 100)
        XCTAssertEqual(b.wert?.einheit, .gramm)
    }

    func testEinheitKlebtAnDerZahl() {
        let b = MengenLeser.lies(menge: "250g", einheit: "")
        XCTAssertEqual(b.wert?.zahl, 250)
        XCTAssertEqual(b.wert?.einheit, .gramm)
    }

    func testCaBleibtCa() {
        let b = MengenLeser.lies(menge: "ca. 200", einheit: "g")
        XCTAssertEqual(b.wert?.zahl, 200)
        XCTAssertEqual(b.wert?.praefix, "ca.")
        // Multiplizieren macht eine Ungefaehr-Angabe nicht genau.
        XCTAssertTrue(MengenSchrift.lesbar(b.wert!).hasPrefix("ca."))
    }

    // MARK: Was NICHT gerechnet wird — der Kern

    func testEtwasBleibtEtwas() {
        guard case .nichtRechenbar(let grund) =
                MengenLeser.lies(menge: "etwas", einheit: "") else {
            return XCTFail("„etwas“ darf keine Zahl werden")
        }
        XCTAssertTrue(grund.contains("Koch"), "Der Grund muss sagen, wer entscheidet")
    }

    func testNachGeschmackUndPriseSindKeineMengen() {
        XCTAssertNil(MengenLeser.lies(menge: "nach Geschmack", einheit: "").wert)
        XCTAssertNil(MengenLeser.lies(menge: "Prise", einheit: "").wert)
        XCTAssertNil(MengenLeser.lies(menge: "n.B.", einheit: "").wert)
    }

    func testLeerIstNichtNull() {
        guard case .nichtRechenbar(let grund) =
                MengenLeser.lies(menge: "", einheit: "g") else {
            return XCTFail("Leer ist eine Luecke, keine Null")
        }
        XCTAssertTrue(grund.contains("ohne Mengenangabe"))
    }

    func testSpanneWirdNichtGestreckt() {
        guard case .nichtRechenbar(let grund) =
                MengenLeser.lies(menge: "2-3", einheit: "Stück") else {
            return XCTFail("Eine Spanne muss ein Mensch festlegen")
        }
        XCTAssertTrue(grund.contains("Spanne"))
    }

    func testUnbekannteEinheitWirdNichtGeraten() {
        XCTAssertNil(MengenLeser.lies(menge: "1", einheit: "Kiste").wert)
        XCTAssertNil(MengenLeser.lies(menge: "2", einheit: "Sack").wert)
    }

    func testZahlOhneEinheitWirdNichtGerechnet() {
        guard case .nichtRechenbar(let grund) =
                MengenLeser.lies(menge: "100", einheit: "") else {
            return XCTFail("100 was?")
        }
        XCTAssertTrue(grund.contains("ohne Einheit"))
    }

    func testWidersprechendeEinheitenWerdenGemeldet() {
        guard case .nichtRechenbar(let grund) =
                MengenLeser.lies(menge: "100 g", einheit: "kg") else {
            return XCTFail("100 g oder 100 kg?")
        }
        XCTAssertTrue(grund.contains("zweimal"))
    }

    func testNullIstNichtsZumHochrechnen() {
        XCTAssertNil(MengenLeser.lies(menge: "0", einheit: "g").wert)
    }

    // MARK: Lesbar schreiben

    func testGrammWerdenKiloWennEsVieleSind() {
        let w = Mengenwert(zahl: 18750, einheit: .gramm)
        XCTAssertEqual(MengenSchrift.lesbar(w), "18,75 kg")
    }

    func testKiloWerdenGrammWennEsWenigeSind() {
        let w = Mengenwert(zahl: 0.25, einheit: .kilogramm)
        XCTAssertEqual(MengenSchrift.lesbar(w), "250 g")
    }

    func testMilliliterWerdenLiter() {
        XCTAssertEqual(MengenSchrift.lesbar(Mengenwert(zahl: 1500, einheit: .milliliter)),
                       "1,5 l")
    }

    func testKnappUnterEinemKiloWirdNichtZu1000Gramm() {
        XCTAssertEqual(MengenSchrift.lesbar(Mengenwert(zahl: 999.9, einheit: .gramm)),
                       "1 kg")
    }

    func testStueckUndBundWerdenNichtUmgestuft() {
        XCTAssertEqual(MengenSchrift.lesbar(Mengenwert(zahl: 2.5, einheit: .stueck)),
                       "2,5 Stück")
        XCTAssertEqual(MengenSchrift.lesbar(Mengenwert(zahl: 1500, einheit: .bund)),
                       "1500 Bund")
    }

    func testDeutschesKomma() {
        XCTAssertEqual(MengenSchrift.zahlText(1.5, stellen: 3), "1,5")
        XCTAssertEqual(MengenSchrift.zahlText(3.0, stellen: 3), "3")
    }

    // MARK: Der Faktor

    func testFaktorAusZweiPortionszahlen() {
        XCTAssertEqual(MengenRechner.faktor(grundPortionen: "4",
                                            zielPortionen: "120").wert, 30)
    }

    func testOhneGrundportionenKeinFaktor() {
        guard case .fehlt(let grund) = MengenRechner.faktor(grundPortionen: "",
                                                            zielPortionen: "120") else {
            return XCTFail("Ohne Grundmenge kann man nicht hochrechnen")
        }
        XCTAssertTrue(grund.contains("für wie viele"))
    }

    func testOhneZielKeinFaktor() {
        guard case .fehlt = MengenRechner.faktor(grundPortionen: "4",
                                                 zielPortionen: "") else {
            return XCTFail("Ohne Ziel kein Faktor")
        }
    }

    func testPortionenMitTextDahinter() {
        XCTAssertEqual(MengenRechner.portionszahl("10 Portionen"), 10)
        XCTAssertEqual(MengenRechner.portionszahl("4 Pers."), 4)
    }

    // MARK: Hochrechnen einer ganzen Rezeptur

    private var rahmsauce: [MengenRechner.Zeile] {
        [
            .init(index: "00", name: "Butter",        menge: "60",     einheit: "g"),
            .init(index: "01", name: "Weizenmehl",    menge: "60",     einheit: "g"),
            .init(index: "02", name: "Milch",         menge: "0,5",    einheit: "l"),
            .init(index: "03", name: "Sahne",         menge: "200",    einheit: "ml"),
            .init(index: "04", name: "Muskat",        menge: "etwas",  einheit: ""),
            .init(index: "05", name: "Petersilie",    menge: "1/2",    einheit: "Bund")
        ]
    }

    func testRahmsauceVonVierAufHundertzwanzig() {
        let h = MengenRechner.rechne(zeilen: rahmsauce, grundPortionen: "4",
                                     zielPortionen: "120")
        XCTAssertNotNil(h)
        guard let h else { return }

        XCTAssertEqual(h.faktor, 30)
        XCTAssertEqual(h.zeilen[0].neueMenge, "1,8 kg")      // 60 g x 30
        XCTAssertEqual(h.zeilen[2].neueMenge, "15 l")        // 0,5 l x 30
        XCTAssertEqual(h.zeilen[3].neueMenge, "6 l")         // 200 ml x 30
        XCTAssertEqual(h.zeilen[5].neueMenge, "15 Bund")     // 1/2 Bund x 30
    }

    func testMuskatBleibtUngerechnetUndWirdGezaehlt() {
        let h = MengenRechner.rechne(zeilen: rahmsauce, grundPortionen: "4",
                                     zielPortionen: "120")!
        let muskat = h.zeilen.first { $0.name == "Muskat" }!
        XCTAssertNil(muskat.neueMenge, "Aus „etwas“ wird nie eine Zahl")
        XCTAssertNotNil(muskat.hinweis)
        XCTAssertEqual(h.anzahlOffen, 1)
        XCTAssertEqual(h.anzahlGerechnet, 5)
        XCTAssertFalse(h.istLueckenlos)
    }

    func testDerBefundSatzNenntDieLueckeZuerst() {
        let h = MengenRechner.rechne(zeilen: rahmsauce, grundPortionen: "4",
                                     zielPortionen: "120")!
        XCTAssertTrue(h.befundSatz.contains("1 von 6"))
        XCTAssertTrue(h.befundSatz.contains("selbst festlegen"))
    }

    func testLueckenloseRezepturSagtDasAuch() {
        let zeilen: [MengenRechner.Zeile] = [
            .init(index: "00", name: "Butter", menge: "60", einheit: "g"),
            .init(index: "01", name: "Mehl",   menge: "60", einheit: "g")
        ]
        let h = MengenRechner.rechne(zeilen: zeilen, grundPortionen: "4", zielPortionen: "8")!
        XCTAssertTrue(h.istLueckenlos)
        XCTAssertEqual(h.zeilen[0].neueMenge, "120 g")
        XCTAssertTrue(h.befundSatz.contains("Alle 2 Zeilen"))
    }

    func testRunterrechnenGehtAuch() {
        let zeilen: [MengenRechner.Zeile] = [
            .init(index: "00", name: "Mehl", menge: "1", einheit: "kg")
        ]
        let h = MengenRechner.rechne(zeilen: zeilen, grundPortionen: "100",
                                     zielPortionen: "10")!
        XCTAssertEqual(h.zeilen[0].neueMenge, "100 g")
    }

    func testOhneFaktorKeineHochrechnung() {
        XCTAssertNil(MengenRechner.rechne(zeilen: rahmsauce, grundPortionen: "",
                                          zielPortionen: "120"))
    }

    func testDieAlteZeileBleibtDanebenLesbar() {
        let h = MengenRechner.rechne(zeilen: rahmsauce, grundPortionen: "4",
                                     zielPortionen: "120")!
        XCTAssertEqual(h.zeilen[0].altText, "60 g")
        XCTAssertEqual(h.zeilen[4].altText, "etwas")
    }
}
