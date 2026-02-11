//
//  KernelDispatcherServiceTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 2, Welle 3: Dispatcher + PRP
//  Testet: KernelDispatcherService — Einsatz/Schritt/Zuordnung CRUD, Queries
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class KernelDispatcherServiceTests: XCTestCase {

    let brain = TheBrain.shared
    let dispatcher = KernelDispatcherService()

    override func setUp() {
        super.setUp()
        brain.killTree(prefix: "^EINSATZ", audit: false)
        brain.killTree(prefix: "^SCHRITT", audit: false)
        brain.killTree(prefix: "^ZUORDNUNG", audit: false)
        brain.killTree(prefix: "^USER", audit: false)
    }

    override func tearDown() {
        brain.killTree(prefix: "^EINSATZ", audit: false)
        brain.killTree(prefix: "^SCHRITT", audit: false)
        brain.killTree(prefix: "^ZUORDNUNG", audit: false)
        brain.killTree(prefix: "^USER", audit: false)
        super.tearDown()
    }

    // MARK: - Einsatz erstellen

    func testEinsatzErstellen() {
        let einsatz = dispatcher.einsatzErstellen(
            name: "Mise en Place",
            dispatcherUserId: "DISP-1"
        )

        XCTAssertFalse(einsatz.id.isEmpty)
        XCTAssertEqual(einsatz.name, "Mise en Place")
        XCTAssertEqual(einsatz.status, .geplant)

        // Aus TheBrain zurückladen
        let loaded = KernelEinsatz.load(id: einsatz.id)
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.name, "Mise en Place")
    }

    func testEinsatzErstellenMitEventID() {
        let einsatz = dispatcher.einsatzErstellen(
            eventID: "EVT-42",
            name: "Service",
            dispatcherUserId: "DISP-1"
        )

        XCTAssertEqual(einsatz.eventID, "EVT-42")
        let loaded = KernelEinsatz.load(id: einsatz.id)
        XCTAssertEqual(loaded?.eventID, "EVT-42")
    }

    func testEinsatzErstellenMitAllenFeldern() {
        let start = Date()
        let ende = start.addingTimeInterval(4 * 3600)

        let einsatz = dispatcher.einsatzErstellen(
            eventID: "EVT-1",
            name: "Abbau",
            bereich: "Küche",
            start: start,
            ende: ende,
            verantwortlicherID: "EMP-1",
            dispatcherUserId: "DISP-1"
        )

        XCTAssertEqual(einsatz.name, "Abbau")
        XCTAssertEqual(einsatz.bereich, "Küche")
        XCTAssertEqual(einsatz.verantwortlicherID, "EMP-1")
        XCTAssertNotNil(einsatz.start)
        XCTAssertNotNil(einsatz.ende)
    }

    // MARK: - Schritt erstellen

    func testSchrittErstellen() {
        let einsatz = dispatcher.einsatzErstellen(name: "Test", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(
            einsatzID: einsatz.id,
            bezeichnung: "Gemüse schneiden",
            dispatcherUserId: "D"
        )

        XCTAssertFalse(schritt.id.isEmpty)
        XCTAssertEqual(schritt.bezeichnung, "Gemüse schneiden")
        XCTAssertEqual(schritt.status, .offen)
        XCTAssertEqual(schritt.einsatzID, einsatz.id)
    }

    func testSchrittErstellenSortIndexAutoIncrement() {
        let einsatz = dispatcher.einsatzErstellen(name: "Test", dispatcherUserId: "D")

        let s1 = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "A", dispatcherUserId: "D")
        let s2 = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "B", dispatcherUserId: "D")
        let s3 = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "C", dispatcherUserId: "D")

        XCTAssertEqual(s1.sortIndex, 0)
        XCTAssertEqual(s2.sortIndex, 1)
        XCTAssertEqual(s3.sortIndex, 2)
    }

    func testSchrittErstellenMitAnweisungUndLevel() {
        let einsatz = dispatcher.einsatzErstellen(name: "Test", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(
            einsatzID: einsatz.id,
            bezeichnung: "Kerntemperatur messen",
            anweisung: "Min. 72°C für 2 Minuten",
            zeitvorgabe: 5,
            level: .einweisung,
            ablageort: "Kühlraum",
            dispatcherUserId: "D"
        )

        XCTAssertEqual(schritt.anweisung, "Min. 72°C für 2 Minuten")
        XCTAssertEqual(schritt.zeitvorgabe, 5)
        XCTAssertEqual(schritt.level, .einweisung)
        XCTAssertEqual(schritt.ablageort, "Kühlraum")
    }

    // MARK: - Mitarbeiter zuweisen

    func testMitarbeiterZuweisen() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")

        let zuordnung = dispatcher.mitarbeiterZuweisen(
            schrittID: schritt.id,
            employeeID: "EMP-1",
            dispatcherUserId: "D"
        )

        XCTAssertEqual(zuordnung.schrittID, schritt.id)
        XCTAssertEqual(zuordnung.employeeID, "EMP-1")
        XCTAssertEqual(zuordnung.status, .offen)
    }

    func testMitarbeiterZuweisenLadbar() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        _ = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        let loaded = KernelZuordnung.load(schrittID: schritt.id, employeeID: "EMP-1")
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.status, .offen)
    }

    // MARK: - Verantwortlichen setzen

    func testVerantwortlichenSetzen() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")

        dispatcher.verantwortlichenSetzen(
            einsatzID: einsatz.id,
            employeeID: "EMP-5",
            dispatcherUserId: "D"
        )

        let verantwortlicher: String? = brain.get("^EINSATZ.\(einsatz.id).verantwortlicher")
        XCTAssertEqual(verantwortlicher, "EMP-5")
    }

    func testVerantwortlichenWechseln() {
        let einsatz = dispatcher.einsatzErstellen(
            name: "Wechsel-Test",
            verantwortlicherID: "EMP-1",
            dispatcherUserId: "D"
        )

        dispatcher.verantwortlichenSetzen(einsatzID: einsatz.id, employeeID: "EMP-2", dispatcherUserId: "D")

        let verantwortlicher: String? = brain.get("^EINSATZ.\(einsatz.id).verantwortlicher")
        XCTAssertEqual(verantwortlicher, "EMP-2")
    }

    // MARK: - Zuordnung entfernen

    func testZuordnungEntfernen() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        _ = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        // Verifiziere Existenz
        XCTAssertNotNil(KernelZuordnung.load(schrittID: schritt.id, employeeID: "EMP-1"))

        dispatcher.zuordnungEntfernen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        XCTAssertNil(KernelZuordnung.load(schrittID: schritt.id, employeeID: "EMP-1"))
    }

    // MARK: - Queries

    func testAlleEinsaetze() {
        let vorher = dispatcher.alleEinsaetze().count

        _ = dispatcher.einsatzErstellen(name: "A", start: Date(), dispatcherUserId: "D")
        _ = dispatcher.einsatzErstellen(name: "B", start: Date().addingTimeInterval(3600), dispatcherUserId: "D")

        let alle = dispatcher.alleEinsaetze()
        XCTAssertEqual(alle.count, vorher + 2)
        // Unsere Eintraege muessen enthalten sein, B nach A (Start sortiert)
        let unsere = alle.filter { $0.name == "A" || $0.name == "B" }
        XCTAssertEqual(unsere.count, 2)
        XCTAssertEqual(unsere.first?.name, "A")
        XCTAssertEqual(unsere.last?.name, "B")
    }

    func testZuordnungenFuerEmployee() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let s1 = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S1", dispatcherUserId: "D")
        let s2 = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S2", dispatcherUserId: "D")
        _ = dispatcher.mitarbeiterZuweisen(schrittID: s1.id, employeeID: "EMP-1", dispatcherUserId: "D")
        _ = dispatcher.mitarbeiterZuweisen(schrittID: s2.id, employeeID: "EMP-1", dispatcherUserId: "D")
        _ = dispatcher.mitarbeiterZuweisen(schrittID: s1.id, employeeID: "EMP-2", dispatcherUserId: "D")

        let emp1 = dispatcher.zuordnungen(fuerEmployeeID: "EMP-1")
        XCTAssertEqual(emp1.count, 2)

        let emp2 = dispatcher.zuordnungen(fuerEmployeeID: "EMP-2")
        XCTAssertEqual(emp2.count, 1)
    }

    func testOffeneBlocker() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        var zuordnung = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        // Blockieren
        zuordnung.statusRaw = ArbeitsschrittStatus.blockiert.rawValue
        zuordnung.blockiertGrundRaw = BlockiertGrund.material.rawValue
        zuordnung.save()

        let blocker = dispatcher.offeneBlocker()
        XCTAssertEqual(blocker.count, 1)
        XCTAssertEqual(blocker.first?.blockiertGrund, .material)
    }

    // MARK: - Level vorschlagen

    func testLevelVorschlagenOhneErfahrung() {
        // Kein ^USER.EMP.erfahrung gesetzt → default 0
        let level = dispatcher.levelVorschlagen(fuerEmployeeID: "NEWBIE")
        XCTAssertEqual(level, .einweisung)
    }

    func testLevelVorschlagenMitErfahrung() {
        brain.set("^USER.EMP-EXP.erfahrung", 3, audit: false)
        let level = dispatcher.levelVorschlagen(fuerEmployeeID: "EMP-EXP")
        XCTAssertEqual(level, .ausbildung)
    }

    func testLevelVorschlagenProfi() {
        brain.set("^USER.EMP-PRO.erfahrung", 10, audit: false)
        let level = dispatcher.levelVorschlagen(fuerEmployeeID: "EMP-PRO")
        XCTAssertEqual(level, .profi)
    }
}
