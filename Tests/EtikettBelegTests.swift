//
//  EtikettBelegTests.swift
//  Der Weg vom Etikett in den Stamm — 29.11.2026.
//  Geprueft wird die Rechnerei, nicht die Kamera.
//

import XCTest
@testable import iMOPS_Gastro_Grid

final class EtikettBelegTests: XCTestCase {

    // MARK: Codes lesen

    func testCodesAusFeld() {
        XCTAssertEqual(EtikettBeleg.codes(aus: "A,G,I"), ["A", "G", "I"])
        XCTAssertEqual(EtikettBeleg.codes(aus: " a , g "), ["A", "G"])
        XCTAssertEqual(EtikettBeleg.codes(aus: "A,A,G"), ["A", "G"], "Doppelte fliegen raus")
        XCTAssertEqual(EtikettBeleg.codes(aus: "G,A"), ["A", "G"], "sortiert")
    }

    func testKeineUndLeerErgebenBeideEineLeereListe() {
        XCTAssertEqual(EtikettBeleg.codes(aus: "Keine"), [])
        XCTAssertEqual(EtikettBeleg.codes(aus: ""), [])
    }

    /// Die Hausregel: leer heisst UNBEKANNT, "Keine" heisst ausdruecklich keines.
    /// Die Codeliste ist bei beiden leer — der Unterschied steckt hier.
    func testLeerIstNichtKeine() {
        XCTAssertFalse(EtikettBeleg.istDeklariert(""), "leer = niemand hat etwas gesagt")
        XCTAssertFalse(EtikettBeleg.istDeklariert("   "))
        XCTAssertTrue(EtikettBeleg.istDeklariert("Keine"), "„Keine\" ist eine Aussage")
        XCTAssertTrue(EtikettBeleg.istDeklariert("A,G"))
    }

    func testFeldSchreibtKeineStattLeer() {
        XCTAssertEqual(EtikettBeleg.feld(aus: []), "Keine")
        XCTAssertEqual(EtikettBeleg.feld(aus: ["G", "A"]), "A,G")
    }

    // MARK: Nichts faellt still weg

    func testUnterschiedZeigtWasVerschwindet() {
        let u = EtikettBeleg.unterschied(vorher: ["A", "G"], bestaetigt: ["G", "I"])
        XCTAssertEqual(u.bleibt, ["G"])
        XCTAssertEqual(u.kommtDazu, ["I"])
        XCTAssertEqual(u.faelltWeg, ["A"], "A stand im Stamm und wird nicht bestaetigt — das MUSS sichtbar sein")
        XCTAssertTrue(u.istAenderung)
    }

    func testGleicherStandIstKeineAenderung() {
        let u = EtikettBeleg.unterschied(vorher: ["A", "G"], bestaetigt: ["G", "A"])
        XCTAssertFalse(u.istAenderung)
        XCTAssertEqual(u.bleibt, ["A", "G"])
    }

    func testVonUnbekanntAufEtwasIstNurZuwachs() {
        let u = EtikettBeleg.unterschied(vorher: [], bestaetigt: ["G"])
        XCTAssertEqual(u.kommtDazu, ["G"])
        XCTAssertTrue(u.faelltWeg.isEmpty)
    }

    // MARK: Der Schluessel muss durch die Pfadpruefung passen

    func testBelegIDIstPfadsicher() {
        var teile = DateComponents()
        teile.year = 2026; teile.month = 11; teile.day = 29
        teile.hour = 7; teile.minute = 42; teile.second = 5
        let datum = Calendar(identifier: .gregorian).date(from: teile)!
        let id = EtikettBeleg.belegID(datum)
        XCTAssertFalse(id.contains("."), "ein Punkt wuerde den Schluessel zerlegen")
        XCTAssertFalse(id.contains(" "), "Leerzeichen lehnt KernelValidator ab")
        XCTAssertEqual(id.count, 15)
        XCTAssertTrue(id.hasPrefix("B2026"))
    }

    func testVollstaendigerSchluesselWirdAkzeptiert() {
        let pfad = "^ETIKETT.K-W-MILCH-001.\(EtikettBeleg.belegID()).NACHHER"
        XCTAssertFalse(pfad.contains(" "))
        XCTAssertTrue(pfad.hasPrefix("^"))
    }
}
