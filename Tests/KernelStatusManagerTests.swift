//
//  KernelStatusManagerTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 2, Welle 3: Dispatcher + PRP
//  Testet: KernelStatusManager — Status-Lifecycle, Propagation, Guards
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class KernelStatusManagerTests: XCTestCase {

    let brain = TheBrain.shared
    let dispatcher = KernelDispatcherService()
    let statusManager = KernelStatusManager()

    override func tearDown() {
        brain.killTree(prefix: "^EINSATZ", audit: false)
        brain.killTree(prefix: "^SCHRITT", audit: false)
        brain.killTree(prefix: "^ZUORDNUNG", audit: false)
        brain.killTree(prefix: "^USER", audit: false)
        super.tearDown()
    }

    // MARK: - Helpers

    /// Erzeugt einen Einsatz + Schritt + Zuordnung und gibt die Zuordnung zurueck.
    private func makeZuordnung() -> KernelZuordnung {
        let einsatz = dispatcher.einsatzErstellen(name: "Test", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "Aufgabe", dispatcherUserId: "D")
        return dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")
    }

    // MARK: - schrittGeoeffnet (Auto-Annahme)

    func testSchrittGeoeffnetSetsAngenommen() {
        var zuordnung = makeZuordnung()
        XCTAssertEqual(zuordnung.status, .offen)

        statusManager.schrittGeoeffnet(zuordnung: &zuordnung, userId: "EMP-1")

        XCTAssertEqual(zuordnung.status, .angenommen)
        XCTAssertNotNil(zuordnung.angenommenZeit)
    }

    func testSchrittGeoeffnetIdempotent() {
        var zuordnung = makeZuordnung()

        statusManager.schrittGeoeffnet(zuordnung: &zuordnung, userId: "EMP-1")
        let erstesAngenommen = zuordnung.angenommenZeit

        // Zweites Mal oeffnen aendert nichts
        statusManager.schrittGeoeffnet(zuordnung: &zuordnung, userId: "EMP-1")

        XCTAssertEqual(zuordnung.angenommenZeit, erstesAngenommen)
    }

    // MARK: - schrittStarten

    func testSchrittStartenAusOffen() {
        var zuordnung = makeZuordnung()

        let ok = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")

        XCTAssertTrue(ok)
        XCTAssertEqual(zuordnung.status, .inArbeit)
        XCTAssertNotNil(zuordnung.startZeit)
        // Auto-Annahme wird mitgemacht
        XCTAssertNotNil(zuordnung.angenommenZeit)
    }

    func testSchrittStartenAusAngenommen() {
        var zuordnung = makeZuordnung()
        statusManager.schrittGeoeffnet(zuordnung: &zuordnung, userId: "EMP-1")
        XCTAssertEqual(zuordnung.status, .angenommen)

        let ok = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")

        XCTAssertTrue(ok)
        XCTAssertEqual(zuordnung.status, .inArbeit)
    }

    func testSchrittStartenAusErledigtFails() {
        var zuordnung = makeZuordnung()

        // Direkt auf erledigt setzen
        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")
        _ = statusManager.schrittFertig(zuordnung: &zuordnung, userId: "EMP-1")
        XCTAssertEqual(zuordnung.status, .erledigt)

        // Nochmal starten darf nicht klappen
        let ok = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")
        XCTAssertFalse(ok)
        XCTAssertEqual(zuordnung.status, .erledigt)
    }

    // MARK: - schrittFertig

    func testSchrittFertig() {
        var zuordnung = makeZuordnung()
        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")

        let ok = statusManager.schrittFertig(zuordnung: &zuordnung, userId: "EMP-1")

        XCTAssertTrue(ok)
        XCTAssertEqual(zuordnung.status, .erledigt)
        XCTAssertNotNil(zuordnung.endeZeit)
    }

    func testSchrittFertigAusOffenFails() {
        var zuordnung = makeZuordnung()

        let ok = statusManager.schrittFertig(zuordnung: &zuordnung, userId: "EMP-1")

        XCTAssertFalse(ok)
        XCTAssertEqual(zuordnung.status, .offen)
    }

    // MARK: - schrittBlockieren

    func testSchrittBlockieren() {
        var zuordnung = makeZuordnung()
        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")

        let ok = statusManager.schrittBlockieren(
            zuordnung: &zuordnung,
            userId: "EMP-1",
            grund: .material
        )

        XCTAssertTrue(ok)
        XCTAssertEqual(zuordnung.status, .blockiert)
        XCTAssertEqual(zuordnung.blockiertGrund, .material)
    }

    func testSchrittBlockierenMitFreitext() {
        var zuordnung = makeZuordnung()
        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")

        let ok = statusManager.schrittBlockieren(
            zuordnung: &zuordnung,
            userId: "EMP-1",
            grund: .sonstiges,
            freitext: "Strom ausgefallen"
        )

        XCTAssertTrue(ok)
        XCTAssertEqual(zuordnung.blockiertFreitext, "Strom ausgefallen")
    }

    func testSchrittBlockierenAusOffenFails() {
        var zuordnung = makeZuordnung()

        let ok = statusManager.schrittBlockieren(
            zuordnung: &zuordnung,
            userId: "EMP-1",
            grund: .material
        )

        XCTAssertFalse(ok)
        XCTAssertEqual(zuordnung.status, .offen)
    }

    // MARK: - blockerLoesen

    func testBlockerLoesen() {
        var zuordnung = makeZuordnung()
        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")
        _ = statusManager.schrittBlockieren(zuordnung: &zuordnung, userId: "EMP-1", grund: .zugang)

        let ok = statusManager.blockerLoesen(zuordnung: &zuordnung, userId: "EMP-1")

        XCTAssertTrue(ok)
        XCTAssertEqual(zuordnung.status, .inArbeit)
        XCTAssertNil(zuordnung.blockiertGrundRaw)
        XCTAssertNil(zuordnung.blockiertFreitext)
    }

    func testBlockerLoesenAusNichtBlockiertFails() {
        var zuordnung = makeZuordnung()
        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")

        // Nicht blockiert → darf nicht "loesen"
        let ok = statusManager.blockerLoesen(zuordnung: &zuordnung, userId: "EMP-1")

        XCTAssertFalse(ok)
        XCTAssertEqual(zuordnung.status, .inArbeit)
    }

    // MARK: - Propagation: Zuordnung → Schritt

    func testPropagationSchrittWirdInArbeit() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        var zuordnung = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")

        // Schritt muss jetzt inArbeit sein
        let reloaded = KernelArbeitsschritt.load(id: schritt.id)
        XCTAssertEqual(reloaded?.status, .inArbeit)
    }

    func testPropagationSchrittWirdErledigt() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        var zuordnung = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")
        _ = statusManager.schrittFertig(zuordnung: &zuordnung, userId: "EMP-1")

        let reloaded = KernelArbeitsschritt.load(id: schritt.id)
        XCTAssertEqual(reloaded?.status, .erledigt)
    }

    func testPropagationSchrittBlockiertWennEineZuordnungBlockiert() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        var z1 = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")
        var z2 = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-2", dispatcherUserId: "D")

        _ = statusManager.schrittStarten(zuordnung: &z1, userId: "EMP-1")
        _ = statusManager.schrittStarten(zuordnung: &z2, userId: "EMP-2")
        _ = statusManager.schrittBlockieren(zuordnung: &z1, userId: "EMP-1", grund: .material)

        let reloaded = KernelArbeitsschritt.load(id: schritt.id)
        XCTAssertEqual(reloaded?.status, .blockiert)
    }

    // MARK: - Propagation: Schritt → Einsatz

    func testPropagationEinsatzWirdLaeuft() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        var zuordnung = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")

        let reloaded = KernelEinsatz.load(id: einsatz.id)
        XCTAssertEqual(reloaded?.status, .laeuft)
    }

    func testPropagationEinsatzWirdAbgeschlossen() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        var zuordnung = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")
        _ = statusManager.schrittFertig(zuordnung: &zuordnung, userId: "EMP-1")

        let reloaded = KernelEinsatz.load(id: einsatz.id)
        XCTAssertEqual(reloaded?.status, .abgeschlossen)
    }

    func testPropagationEinsatzWirdKritisch() {
        let einsatz = dispatcher.einsatzErstellen(name: "E", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "S", dispatcherUserId: "D")
        var zuordnung = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "EMP-1", dispatcherUserId: "D")

        _ = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "EMP-1")
        _ = statusManager.schrittBlockieren(zuordnung: &zuordnung, userId: "EMP-1", grund: .abhaengigkeit)

        let reloaded = KernelEinsatz.load(id: einsatz.id)
        XCTAssertEqual(reloaded?.status, .kritisch)
    }

    // MARK: - Full Lifecycle

    func testFullLifecycle() {
        let einsatz = dispatcher.einsatzErstellen(name: "Catering", dispatcherUserId: "D")
        let schritt = dispatcher.schrittErstellen(einsatzID: einsatz.id, bezeichnung: "Vorbereitung", dispatcherUserId: "D")
        var zuordnung = dispatcher.mitarbeiterZuweisen(schrittID: schritt.id, employeeID: "Koch-1", dispatcherUserId: "D")

        // 1. Offen
        XCTAssertEqual(zuordnung.status, .offen)

        // 2. Geoeffnet → Angenommen
        statusManager.schrittGeoeffnet(zuordnung: &zuordnung, userId: "Koch-1")
        XCTAssertEqual(zuordnung.status, .angenommen)

        // 3. Starten → In Arbeit
        let started = statusManager.schrittStarten(zuordnung: &zuordnung, userId: "Koch-1")
        XCTAssertTrue(started)
        XCTAssertEqual(zuordnung.status, .inArbeit)

        // 4. Blockieren
        let blocked = statusManager.schrittBlockieren(zuordnung: &zuordnung, userId: "Koch-1", grund: .material)
        XCTAssertTrue(blocked)
        XCTAssertEqual(zuordnung.status, .blockiert)

        // Einsatz ist jetzt kritisch
        XCTAssertEqual(KernelEinsatz.load(id: einsatz.id)?.status, .kritisch)

        // 5. Blocker loesen
        let unblocked = statusManager.blockerLoesen(zuordnung: &zuordnung, userId: "Koch-1")
        XCTAssertTrue(unblocked)
        XCTAssertEqual(zuordnung.status, .inArbeit)

        // 6. Fertig
        let done = statusManager.schrittFertig(zuordnung: &zuordnung, userId: "Koch-1")
        XCTAssertTrue(done)
        XCTAssertEqual(zuordnung.status, .erledigt)

        // Einsatz muss abgeschlossen sein
        XCTAssertEqual(KernelEinsatz.load(id: einsatz.id)?.status, .abgeschlossen)
    }

    // MARK: - EinsatzStatus.berechne

    func testEinsatzStatusBerechneAusLeerenSchritten() {
        let status = EinsatzStatus.berechne(aus: [])
        XCTAssertEqual(status, .geplant)
    }

    func testEinsatzStatusBerechneAlleErledigt() {
        let status = EinsatzStatus.berechne(aus: [.erledigt, .erledigt, .abgenommen])
        XCTAssertEqual(status, .abgeschlossen)
    }

    func testEinsatzStatusBerechneMitBlocker() {
        let status = EinsatzStatus.berechne(aus: [.inArbeit, .offen], hatBlocker: true)
        XCTAssertEqual(status, .kritisch)
    }

    func testEinsatzStatusBerechneMitAktiven() {
        let status = EinsatzStatus.berechne(aus: [.inArbeit, .offen])
        XCTAssertEqual(status, .laeuft)
    }

    func testEinsatzStatusBerechneNurOffen() {
        let status = EinsatzStatus.berechne(aus: [.offen, .offen])
        XCTAssertEqual(status, .geplant)
    }

    // MARK: - ArbeitsschrittStatus Transitions

    func testKannWechselnZuErlaubteUebergaenge() {
        XCTAssertTrue(ArbeitsschrittStatus.offen.kannWechselnZu(.angenommen))
        XCTAssertTrue(ArbeitsschrittStatus.offen.kannWechselnZu(.inArbeit))
        XCTAssertTrue(ArbeitsschrittStatus.angenommen.kannWechselnZu(.inArbeit))
        XCTAssertTrue(ArbeitsschrittStatus.inArbeit.kannWechselnZu(.erledigt))
        XCTAssertTrue(ArbeitsschrittStatus.inArbeit.kannWechselnZu(.blockiert))
        XCTAssertTrue(ArbeitsschrittStatus.blockiert.kannWechselnZu(.inArbeit))
        XCTAssertTrue(ArbeitsschrittStatus.erledigt.kannWechselnZu(.abgenommen))
    }

    func testKannWechselnZuVerboteneUebergaenge() {
        XCTAssertFalse(ArbeitsschrittStatus.offen.kannWechselnZu(.erledigt))
        XCTAssertFalse(ArbeitsschrittStatus.offen.kannWechselnZu(.blockiert))
        XCTAssertFalse(ArbeitsschrittStatus.erledigt.kannWechselnZu(.inArbeit))
        XCTAssertFalse(ArbeitsschrittStatus.erledigt.kannWechselnZu(.offen))
        XCTAssertFalse(ArbeitsschrittStatus.blockiert.kannWechselnZu(.erledigt))
        XCTAssertFalse(ArbeitsschrittStatus.abgenommen.kannWechselnZu(.offen))
    }
}
