//
//  BuffettafelTests.swift
//  Der Bildschirm am Buffet — 29.11.2026, Stufe 0.
//
//  Der Kern dieser Tests: ein Gericht in Prüfung darf auf dem Schirm
//  nicht aussehen, als enthielte es keines der 14.
//

import XCTest
@testable import iMOPS_Gastro_Grid

final class BuffettafelTests: XCTestCase {

    // MARK: Hilfen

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

    private func matrix(_ g: [AushangMatrixBauer.Eingang],
                        betrieb: String = "Testküche",
                        anschrift: String = "Musterweg 1") -> AushangMatrix {
        AushangMatrixBauer.baue(gerichte: g, betrieb: betrieb,
                                anschrift: anschrift, stand: "29.11.2026")
    }

    private func tafel(_ g: [AushangMatrixBauer.Eingang],
                       freigabeVon: String = "Küchenleitung") -> TafelErgebnis {
        BuffettafelBauer.baue(matrix: matrix(g), freigabeVon: freigabeVon)
    }

    private var rahmsauce: AushangMatrixBauer.Eingang {
        gericht("R1", "Rahmsauce",
                zeilen: [zeile("Butter", ["G"]), zeile("Weizenmehl", ["A"])],
                allergene: ["A", "G"])
    }

    // MARK: Eine Lücke sperrt auch den Bildschirm

    func testOhneBetriebKeineTafel() {
        let e = BuffettafelBauer.baue(matrix: matrix([rahmsauce], betrieb: ""),
                                      freigabeVon: "Küchenleitung")
        guard case .gesperrt(let grund) = e else { return XCTFail("Darf keine Tafel geben") }
        XCTAssertTrue(grund.contains("Art. 8 LMIV"))
    }

    func testOhneAnschriftKeineTafel() {
        let e = BuffettafelBauer.baue(matrix: matrix([rahmsauce], anschrift: "  "),
                                      freigabeVon: "Küchenleitung")
        guard case .gesperrt = e else { return XCTFail("Darf keine Tafel geben") }
    }

    func testOhneFreigeberKeineTafel() {
        guard case .gesperrt(let grund) = tafel([rahmsauce], freigabeVon: "   ") else {
            return XCTFail("Jemand muss geprüft haben, was am Buffet hängt")
        }
        XCTAssertTrue(grund.contains("Freigeber"))
    }

    func testOhneGerichtKeineTafel() {
        guard case .gesperrt = tafel([]) else { return XCTFail("Leere Tafel ist keine Tafel") }
    }

    // MARK: Ein geprüftes Gericht

    func testGeprueftesGerichtZeigtSeineAllergeneImWortlaut() {
        let t = tafel([rahmsauce]).tafelOderNil
        XCTAssertNotNil(t)
        let g = t!.gerichte[0]
        XCTAssertFalse(g.inPruefung)
        XCTAssertNil(g.hinweis)
        XCTAssertEqual(g.allergene.map(\.code), ["A", "G"])
        XCTAssertTrue(g.allergene[1].text.contains("Milch"),
                      "Der Gast liest den Wortlaut, nicht den Buchstaben")
    }

    func testDieArtStehtDabei() {
        let t = tafel([rahmsauce]).tafelOderNil!
        XCTAssertEqual(t.gerichte[0].arten, ["A: Weizen"])
    }

    func testGerichtOhneAllergenHatEineLeereListeUndIstTrotzdemGeprueft() {
        let t = tafel([gericht("R1", "Salzkartoffeln",
                               zeilen: [zeile("Kartoffeln", [])], allergene: [])]).tafelOderNil!
        XCTAssertTrue(t.gerichte[0].allergene.isEmpty)
        XCTAssertFalse(t.gerichte[0].inPruefung,
                       "Leer heisst hier „keines der 14“ — das ist eine geprüfte Aussage")
    }

    // MARK: Der Kern — in Prüfung behauptet nichts

    func testInPruefungHatKeineAllergenlisteSondernEinenHinweis() {
        let t = tafel([gericht("R1", "Caesar Salad",
                               zeilen: [zeile("Hausdressing", [], belegt: false)],
                               allergene: [])]).tafelOderNil!
        let g = t.gerichte[0]
        XCTAssertTrue(g.inPruefung)
        XCTAssertTrue(g.allergene.isEmpty)
        XCTAssertTrue(g.arten.isEmpty)
        XCTAssertTrue(g.zusatz.isEmpty)
        XCTAssertEqual(g.hinweis, BuffettafelBauer.pruefSatz)
        XCTAssertEqual(t.anzahlInPruefung, 1)
    }

    func testDerKuechenGrundGehtNichtAnDenGast() {
        let t = tafel([gericht("R1", "Caesar Salad",
                               zeilen: [zeile("Hausdressing", [], belegt: false)],
                               allergene: [])]).tafelOderNil!
        let hinweis = t.gerichte[0].hinweis ?? ""
        XCTAssertFalse(hinweis.contains("UNVOLLSTÄNDIG"),
                       "„UNVOLLSTÄNDIG — 3 Zutaten ohne Stammsatz“ ist ein Satz für die Küche")
        XCTAssertTrue(hinweis.contains("Küchenteam"))
    }

    func testNichtAbgezeichnetesGerichtStehtAuchInPruefung() {
        let t = tafel([gericht("R1", "Rinderroulade", zeilen: [zeile("Butter", ["G"])],
                               allergene: ["G"], abgezeichnet: nil)]).tafelOderNil!
        XCTAssertTrue(t.gerichte[0].inPruefung)
        XCTAssertTrue(t.gerichte[0].allergene.isEmpty)
    }

    // MARK: Zusatzstoffe

    func testZusatzstoffeKommenMitKlartext() {
        let t = tafel([gericht("R1", "Kochschinken",
                               zeilen: [zeile("Schinken", ["G"], zusatz: [8, 11])],
                               allergene: ["G"], zusatz: [8, 11])]).tafelOderNil!
        XCTAssertEqual(t.gerichte[0].zusatz.map(\.nummer), [8, 11])
        XCTAssertEqual(t.gerichte[0].zusatz.map(\.klartext),
                       ["mit Phosphat", "mit Nitritpökelsalz"])
    }

    // MARK: Der Schirm muss merken, dass er alt ist

    func testStandStehtLesbarUndMaschinenlesbarDrin() {
        let wann = Date(timeIntervalSince1970: 1_796_000_000)
        guard case .tafel(let t) = BuffettafelBauer.baue(matrix: matrix([rahmsauce]),
                                                         freigabeVon: "Küchenleitung",
                                                         jetzt: wann) else {
            return XCTFail("Tafel erwartet")
        }
        XCTAssertTrue(t.stand.contains("Uhr"))
        XCTAssertTrue(t.standISO.contains("T"), "Ohne ISO-Zeit kann der Schirm nicht "
                      + "merken, dass er eine alte Tafel zeigt")
        XCTAssertEqual(t.standISO, BuffettafelBauer.isoStand(wann))
    }

    // MARK: Legenden und Fuss

    func testAllergenlegendeHatAlleVierzehn() {
        let t = tafel([rahmsauce]).tafelOderNil!
        XCTAssertEqual(t.legendeAllergene.count, 14)
    }

    func testFusshinweisIstDerselbeWieAufDemPapier() {
        let t = tafel([rahmsauce]).tafelOderNil!
        XCTAssertEqual(t.fusshinweis, AushangMatrixBauer.fusshinweis)
        XCTAssertTrue(t.fusshinweis.contains("ersetzt keine Angabe"))
    }

    // MARK: Das JSON, das der Schirm liest

    func testJsonLaesstSichLesenUndEnthaeltDieVersion() throws {
        let t = tafel([rahmsauce]).tafelOderNil!
        let daten = try XCTUnwrap(BuffettafelBauer.json(t))
        let zurueck = try JSONDecoder().decode(Buffettafel.self, from: daten)
        XCTAssertEqual(zurueck, t)
        XCTAssertEqual(zurueck.version, BuffettafelBauer.version)
    }

    func testJsonEnthaeltKeinenKuechenGrund() throws {
        let t = tafel([gericht("R1", "Caesar Salad",
                               zeilen: [zeile("Hausdressing", [], belegt: false)],
                               allergene: [])]).tafelOderNil!
        let text = String(data: try XCTUnwrap(BuffettafelBauer.json(t)), encoding: .utf8) ?? ""
        XCTAssertFalse(text.contains("UNVOLLSTÄNDIG"))
        XCTAssertFalse(text.contains("Stammsatz"),
                       "Was die Küche angeht, verlässt den Rechner nicht")
    }
}
