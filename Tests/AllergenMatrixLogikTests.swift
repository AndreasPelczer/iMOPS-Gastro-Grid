//
//  AllergenMatrixLogikTests.swift
//  Der Riegel vom 29.11.2026: die Matrix darf kein stilles "nein" ueber
//  einem gerechneten "ja" anzeigen.
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class AllergenMatrixLogikTests: XCTestCase {

    private func z(_ code: String, getippt: [String] = [], kreuz: [String] = [],
                   gerechnet: [String]? = nil) -> MatrixZelle {
        AllergenMatrixLogik.zelle(code: code, getippt: getippt,
                                  kreuz: kreuz, gerechnet: gerechnet)
    }

    // MARK: Ohne Rechnung — die Handliste gilt, aber unbestaetigt

    func testOhneZutatenGiltDieHandliste() {
        XCTAssertEqual(z("G", getippt: ["G"]), .getippt)
        XCTAssertEqual(z("A", kreuz: ["A"]), .kreuz)
        XCTAssertEqual(z("C"), .leer)
    }

    // MARK: Der gefaehrliche Fall

    func testGerechnetAberNichtGetipptIstEinWiderspruch() {
        // Allgaeuer Rahmsauce, 29.11.: Handliste sagt G, die Zutaten sagen G und I.
        XCTAssertEqual(z("G", getippt: ["G"], gerechnet: ["G", "I"]), .getippt)
        XCTAssertEqual(z("I", getippt: ["G"], gerechnet: ["G", "I"]), .nurGerechnet,
                       "Sellerie steht in den Zutaten, nicht in der Handliste — das MUSS auffallen.")
    }

    func testGetipptAberNichtGerechnetIstBegruendungspflichtig() {
        XCTAssertEqual(z("A", getippt: ["A"], gerechnet: ["G"]), .nurGetippt)
    }

    func testBeideEinigGibtEinenHaken() {
        XCTAssertEqual(z("G", getippt: ["G"], gerechnet: ["G"]), .getippt)
    }

    // MARK: Leer ist nicht unbekannt — die Hausregel

    func testLeeresErgebnisIstNichtDasselbeWieNichtGerechnet() {
        // [] heisst: gerechnet, nichts gefunden. nil heisst: gar nicht gerechnet.
        XCTAssertEqual(z("A", getippt: ["A"], gerechnet: []), .nurGetippt)
        XCTAssertEqual(z("A", getippt: ["A"], gerechnet: nil), .getippt)
    }

    func testKreuzkontaminationNurWennNichtsAnderesGilt() {
        XCTAssertEqual(z("D", kreuz: ["D"], gerechnet: ["G"]), .kreuz)
        XCTAssertEqual(z("D", getippt: ["D"], kreuz: ["D"], gerechnet: ["D"]), .getippt)
    }

    func testUnbeteiligterCodeBleibtLeer() {
        XCTAssertEqual(z("N", getippt: ["A"], kreuz: ["C"], gerechnet: ["G", "I"]), .leer)
    }
}
