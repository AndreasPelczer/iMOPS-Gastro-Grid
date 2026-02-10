//
//  PRPStoreExtendedTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 2, Welle 3: Dispatcher + PRP
//  Testet: FoodDefenceStore, FoodFraudStore, InternalAuditStore,
//          KPIStore, PestControlStore, RecallStore
//
//  Die 4 bereits getesteten Stores (Supplier, Cleaning, Temperature, Allergen)
//  befinden sich in PRPStoreTests.swift.
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class PRPStoreExtendedTests: XCTestCase {

    let brain = TheBrain.shared

    override func tearDown() {
        brain.killTree(prefix: "^FOODDEFENCE", audit: false)
        brain.killTree(prefix: "^FOODFRAUD", audit: false)
        brain.killTree(prefix: "^IFSAUDIT", audit: false)
        brain.killTree(prefix: "^ABWEICHUNG", audit: false)
        brain.killTree(prefix: "^KPI", audit: false)
        brain.killTree(prefix: "^SCHAEDLING", audit: false)
        brain.killTree(prefix: "^RUECKRUF", audit: false)
        brain.killTree(prefix: "^LIEFERANT", audit: false)
        brain.killTree(prefix: "^NAV", audit: false)
        super.tearDown()
    }

    // MARK: - FoodDefenceStore

    func testFoodDefenceStartCheck() {
        let store = FoodDefenceStore()
        brain.set("^NAV.ACTIVE_USER", "PRUEFER-1", audit: false)

        let datum = store.startCheck()

        XCTAssertFalse(datum.isEmpty)
        XCTAssertEqual(store.checks.count, 1)
        XCTAssertEqual(store.checks.first?.pruefer, "PRUEFER-1")
        // Default-Items muessen angelegt sein
        XCTAssertEqual(store.checks.first?.items.count, foodDefenceDefaultItems.count)
    }

    func testFoodDefenceAnswerItem() {
        let store = FoodDefenceStore()
        let datum = store.startCheck()

        store.answerItem(datum: datum, index: 0, antwort: "ja")
        store.answerItem(datum: datum, index: 1, antwort: "nein")
        store.answerItem(datum: datum, index: 2, antwort: "n/a")

        let check = store.loadCheck(datum: datum)
        XCTAssertEqual(check?.items[0].antwort, "ja")
        XCTAssertEqual(check?.items[1].antwort, "nein")
        XCTAssertEqual(check?.items[2].antwort, "n/a")
    }

    func testFoodDefenceScoreCalculation() {
        let store = FoodDefenceStore()
        let datum = store.startCheck()

        // 2 ja, 1 nein, 1 n/a → 2/3 = 66.67%
        store.answerItem(datum: datum, index: 0, antwort: "ja")
        store.answerItem(datum: datum, index: 1, antwort: "ja")
        store.answerItem(datum: datum, index: 2, antwort: "nein")
        store.answerItem(datum: datum, index: 3, antwort: "n/a")

        let check = store.loadCheck(datum: datum)
        XCTAssertNotNil(check)
        // 2 ja / (2 ja + 1 nein) = 66.67
        XCTAssertEqual(check!.score, 2.0 / 3.0 * 100.0, accuracy: 0.01)
    }

    func testFoodDefenceCompleteCheck() {
        let store = FoodDefenceStore()
        let datum = store.startCheck()

        store.completeCheck(datum: datum, notizen: "Alles OK")

        let notizen: String? = brain.get("^FOODDEFENCE.\(datum).NOTIZEN")
        XCTAssertEqual(notizen, "Alles OK")
    }

    // MARK: - FoodFraudStore

    func testFoodFraudAddAssessment() {
        let store = FoodFraudStore()
        brain.set("^NAV.ACTIVE_USER", "BEWERTER-1", audit: false)
        brain.set("^LIEFERANT.LF01.NAME", "Metro AG", audit: false)

        store.addAssessment(
            lieferantId: "LF01",
            wirtschaftsdruck: 2,
            historisch: 1,
            lieferkette: 3,
            geografie: 2,
            preisanomalie: 1,
            massnahmen: "Stichproben verdoppeln"
        )

        XCTAssertEqual(store.assessments.count, 1)
        let a = store.assessments.first!
        XCTAssertEqual(a.lieferantId, "LF01")
        XCTAssertEqual(a.lieferantName, "Metro AG")
        XCTAssertEqual(a.wirtschaftsdruck, 2)
        XCTAssertEqual(a.risikoGesamt, 9)
        XCTAssertEqual(a.risikoLevel, "Niedrig")
    }

    func testFoodFraudRisikoLevels() {
        // Niedrig: < 10
        let niedrig = FoodFraudData(
            lieferantId: "A", lieferantName: "A", datum: "D",
            wirtschaftsdruck: 1, historisch: 1, lieferkette: 1, geografie: 1, preisanomalie: 1,
            massnahmen: "", bewerter: "", notizen: ""
        )
        XCTAssertEqual(niedrig.risikoLevel, "Niedrig")

        // Mittel: 10-14
        let mittel = FoodFraudData(
            lieferantId: "B", lieferantName: "B", datum: "D",
            wirtschaftsdruck: 2, historisch: 2, lieferkette: 2, geografie: 2, preisanomalie: 2,
            massnahmen: "", bewerter: "", notizen: ""
        )
        XCTAssertEqual(mittel.risikoLevel, "Mittel")

        // Hoch: 15-19
        let hoch = FoodFraudData(
            lieferantId: "C", lieferantName: "C", datum: "D",
            wirtschaftsdruck: 4, historisch: 3, lieferkette: 4, geografie: 2, preisanomalie: 3,
            massnahmen: "", bewerter: "", notizen: ""
        )
        XCTAssertEqual(hoch.risikoLevel, "Hoch")

        // Kritisch: >= 20
        let kritisch = FoodFraudData(
            lieferantId: "D", lieferantName: "D", datum: "D",
            wirtschaftsdruck: 5, historisch: 5, lieferkette: 5, geografie: 5, preisanomalie: 5,
            massnahmen: "", bewerter: "", notizen: ""
        )
        XCTAssertEqual(kritisch.risikoLevel, "Kritisch")
        XCTAssertEqual(kritisch.risikoGesamt, 25)
    }

    // MARK: - InternalAuditStore

    func testInternalAuditPlanAndStart() {
        let store = InternalAuditStore()

        store.planAudit(datum: "2026-03-15", bereich: "Küche", auditor: "QM-Chef")

        XCTAssertEqual(store.audits.count, 1)
        XCTAssertEqual(store.audits.first?.bereich, "Küche")
        XCTAssertEqual(store.audits.first?.status, "geplant")

        let auditId = store.audits.first!.id
        store.startAudit(auditId: auditId)

        XCTAssertEqual(store.audits.first?.status, "durchgefuehrt")
    }

    func testInternalAuditComplete() {
        let store = InternalAuditStore()
        store.planAudit(datum: "2026-03-15", bereich: "Lager")

        let auditId = store.audits.first!.id
        store.startAudit(auditId: auditId)
        store.completeAudit(auditId: auditId, score: 87.5, abweichungen: 3)

        let audit = store.audits.first!
        XCTAssertEqual(audit.status, "abgeschlossen")
        XCTAssertEqual(audit.score, 87.5)
        XCTAssertEqual(audit.abweichungenAnzahl, 3)
        XCTAssertFalse(audit.abgeschlossenAm.isEmpty)
    }

    func testInternalAuditDeviationLifecycle() {
        let store = InternalAuditStore()
        store.planAudit(datum: "2026-03-15", bereich: "Küche")
        let auditId = store.audits.first!.id

        store.addDeviation(
            auditId: auditId,
            beschreibung: "Temperaturlog fehlt",
            schwere: "major",
            bereich: "Kühlraum",
            ifsReferenz: "IFS 4.2.1",
            massnahme: "Schulung durchführen",
            verantwortlich: "Koch-1",
            faellig: "2026-04-01"
        )

        XCTAssertEqual(store.deviations.count, 1)
        XCTAssertEqual(store.offeneAbweichungen.count, 1)

        let devId = store.deviations.first!.id
        store.closeDeviation(deviationId: devId)

        XCTAssertEqual(store.offeneAbweichungen.count, 0)
        XCTAssertFalse(store.deviations.first!.geschlossenAm.isEmpty)
    }

    func testInternalAuditVerifyEffectiveness() {
        let store = InternalAuditStore()
        store.planAudit(datum: "2026-03-15", bereich: "Küche")
        let auditId = store.audits.first!.id

        store.addDeviation(
            auditId: auditId, beschreibung: "Fehler",
            schwere: "minor", bereich: "Test"
        )
        let devId = store.deviations.first!.id

        store.closeDeviation(deviationId: devId)
        store.verifyEffectiveness(deviationId: devId, notizen: "Massnahme wirksam")

        let dev = store.deviations.first!
        XCTAssertTrue(dev.wirksamkeitGeprueft)
        XCTAssertFalse(dev.wirksamkeitDatum.isEmpty)
        XCTAssertEqual(dev.wirksamkeitNotizen, "Massnahme wirksam")
    }

    // MARK: - KPIStore

    func testKPISetMetric() {
        let store = KPIStore()
        brain.set("^NAV.ACTIVE_USER", "QM", audit: false)

        store.setMetric(type: .auditScore, wert: 92.0, ziel: 85.0)

        XCTAssertEqual(store.metrics.count, 1)
        XCTAssertEqual(store.metrics.first?.wert, 92.0)
        XCTAssertEqual(store.metrics.first?.ziel, 85.0)
    }

    func testKPIIsOnTargetHigherIsBetter() {
        // auditScore: higher is better
        let onTarget = KPIData(period: "2026-02", typ: "audit", wert: 90.0, ziel: 85.0, notizen: "")
        XCTAssertTrue(onTarget.isOnTarget)

        let offTarget = KPIData(period: "2026-02", typ: "audit", wert: 70.0, ziel: 85.0, notizen: "")
        XCTAssertFalse(offTarget.isOnTarget)
    }

    func testKPIIsOnTargetLowerIsBetter() {
        // complaints: lower is better
        let onTarget = KPIData(period: "2026-02", typ: "reklamation", wert: 2.0, ziel: 5.0, notizen: "")
        XCTAssertTrue(onTarget.isOnTarget)

        let offTarget = KPIData(period: "2026-02", typ: "reklamation", wert: 8.0, ziel: 5.0, notizen: "")
        XCTAssertFalse(offTarget.isOnTarget)
    }

    func testKPILatestAndPrevious() {
        let store = KPIStore()

        // Manuell 2 Perioden setzen
        brain.set("^KPI.2026-01.audit.WERT", 80.0, audit: false)
        brain.set("^KPI.2026-01.audit.ZIEL", 85.0, audit: false)
        brain.set("^KPI.2026-02.audit.WERT", 92.0, audit: false)
        brain.set("^KPI.2026-02.audit.ZIEL", 85.0, audit: false)

        store.refresh()

        let latest = store.latestMetric(type: .auditScore)
        XCTAssertEqual(latest?.period, "2026-02")
        XCTAssertEqual(latest?.wert, 92.0)

        let prev = store.previousMetric(type: .auditScore)
        XCTAssertEqual(prev?.period, "2026-01")
        XCTAssertEqual(prev?.wert, 80.0)
    }

    func testIFSMetricTypeLowerIsBetter() {
        XCTAssertTrue(IFSMetricType.complaints.lowerIsBetter)
        XCTAssertTrue(IFSMetricType.deviations.lowerIsBetter)
        XCTAssertTrue(IFSMetricType.recallTime.lowerIsBetter)
        XCTAssertFalse(IFSMetricType.training.lowerIsBetter)
        XCTAssertFalse(IFSMetricType.auditScore.lowerIsBetter)
        XCTAssertFalse(IFSMetricType.supplierRating.lowerIsBetter)
    }

    // MARK: - PestControlStore

    func testPestControlAddStation() {
        let store = PestControlStore()

        store.addStation(nr: "K01", ort: "Küche Eingang", typ: "Köderbox", intervall: 14)

        XCTAssertEqual(store.stations.count, 1)
        XCTAssertEqual(store.stations.first?.nr, "K01")
        XCTAssertEqual(store.stations.first?.ort, "Küche Eingang")
        XCTAssertEqual(store.stations.first?.typ, "Köderbox")
        XCTAssertEqual(store.stations.first?.intervall, 14)
        XCTAssertTrue(store.stations.first?.aktiv ?? false)
    }

    func testPestControlRecordCheck() {
        let store = PestControlStore()
        store.addStation(nr: "K01", ort: "Küche", typ: "Köderbox")

        let stationId = store.stations.first!.id
        store.recordCheck(stationId: stationId, befund: "Keine", notizen: "Alles sauber")

        XCTAssertEqual(store.recentChecks.count, 1)
        XCTAssertEqual(store.recentChecks.first?.befund, "Keine")
        XCTAssertEqual(store.recentChecks.first?.notizen, "Alles sauber")
    }

    func testPestControlDueStations() {
        let store = PestControlStore()

        // Station ohne letzte Kontrolle = immer fällig
        let id = "DUE01"
        brain.set("^SCHAEDLING.STATION.\(id).NR", "K99", audit: false)
        brain.set("^SCHAEDLING.STATION.\(id).ORT", "Lager", audit: false)
        brain.set("^SCHAEDLING.STATION.\(id).TYP", "Falle", audit: false)
        brain.set("^SCHAEDLING.STATION.\(id).INTERVALL", 7, audit: false)
        brain.set("^SCHAEDLING.STATION.\(id).AKTIV", "true", audit: false)
        // LETZTE_KONTROLLE nicht gesetzt → istFaellig = true

        store.refresh()

        XCTAssertEqual(store.dueStations.count, 1)
        XCTAssertEqual(store.dueStations.first?.nr, "K99")
    }

    func testPestControlInactiveStationNotDue() {
        let id = "INACT01"
        brain.set("^SCHAEDLING.STATION.\(id).NR", "K50", audit: false)
        brain.set("^SCHAEDLING.STATION.\(id).ORT", "Alt", audit: false)
        brain.set("^SCHAEDLING.STATION.\(id).TYP", "UV-Lampe", audit: false)
        brain.set("^SCHAEDLING.STATION.\(id).AKTIV", "false", audit: false)

        let store = PestControlStore()
        store.refresh()

        XCTAssertEqual(store.dueStations.count, 0)
    }

    func testPestControlRecordCheckUpdatesLetzteKontrolle() {
        let store = PestControlStore()
        store.addStation(nr: "K01", ort: "Küche", typ: "Köderbox", intervall: 30)

        let stationId = store.stations.first!.id
        store.recordCheck(stationId: stationId, befund: "Keine")

        store.refresh()
        XCTAssertFalse(store.stations.first!.letzteKontrolle.isEmpty)
    }

    // MARK: - RecallStore

    func testRecallStartSimulation() {
        let store = RecallStore()
        brain.set("^NAV.ACTIVE_USER", "LEITER-1", audit: false)

        let id = store.startSimulation(szenario: "Salmonellen in Charge X", produkt: "Hähnchen", charge: "CH-2026-001")

        XCTAssertFalse(id.isEmpty)
        XCTAssertEqual(store.simulations.count, 1)

        let sim = store.simulations.first!
        XCTAssertEqual(sim.szenario, "Salmonellen in Charge X")
        XCTAssertEqual(sim.produkt, "Hähnchen")
        XCTAssertEqual(sim.charge, "CH-2026-001")
        XCTAssertFalse(sim.start.isEmpty)
    }

    func testRecallMarkIdentified() {
        let store = RecallStore()
        let id = store.startSimulation(szenario: "Test", produkt: "Produkt")

        store.markIdentified(simulationId: id)
        store.refresh()

        XCTAssertFalse(store.simulations.first!.identifiziert.isEmpty)
    }

    func testRecallMarkContacted() {
        let store = RecallStore()
        let id = store.startSimulation(szenario: "Test", produkt: "Produkt")

        store.markContacted(simulationId: id, kundenIdentifiziert: 50, kundenKontaktiert: 45)
        store.refresh()

        let sim = store.simulations.first!
        XCTAssertEqual(sim.kundenIdentifiziert, 50)
        XCTAssertEqual(sim.kundenKontaktiert, 45)
        XCTAssertFalse(sim.kontaktiert.isEmpty)
    }

    func testRecallCompleteSimulation() {
        let store = RecallStore()
        let id = store.startSimulation(szenario: "Test", produkt: "Produkt")

        store.completeSimulation(
            simulationId: id,
            wareZurueckProzent: 95.0,
            notizen: "Erfolgreich",
            lessonsLearned: "Schneller kommunizieren"
        )
        store.refresh()

        let sim = store.simulations.first!
        XCTAssertFalse(sim.abgeschlossen.isEmpty)
        XCTAssertEqual(sim.wareZurueckProzent, 95.0)
        XCTAssertEqual(sim.notizen, "Erfolgreich")
        XCTAssertEqual(sim.lessonsLearned, "Schneller kommunizieren")
        // Simulation innerhalb 4h → Ziel erreicht
        XCTAssertTrue(sim.zielErreicht)
    }

    func testRecallDauerMinuten() {
        let df = ISO8601DateFormatter()
        let start = Date()
        let end = start.addingTimeInterval(90 * 60) // 90 Minuten

        let sim = RecallData(
            id: "X", datum: "2026-02-10", leiter: "L",
            szenario: "Test", produkt: "P", charge: "C",
            start: df.string(from: start),
            identifiziert: "", kontaktiert: "",
            abgeschlossen: df.string(from: end),
            kundenIdentifiziert: 0, kundenKontaktiert: 0,
            wareZurueckProzent: 0, zielErreicht: false,
            notizen: "", lessonsLearned: ""
        )

        XCTAssertEqual(sim.dauerMinuten, 90)
    }

    // MARK: - DeviationData Edge Cases

    func testDeviationIstOffen() {
        let dev = DeviationData(
            id: "D1", auditId: "A1", beschreibung: "Test",
            schwere: "minor", bereich: "Küche", ifsReferenz: "",
            massnahme: "", verantwortlich: "", faellig: "2026-04-01",
            geschlossenAm: "", geschlossenVon: "",
            wirksamkeitGeprueft: false, wirksamkeitDatum: "",
            wirksamkeitNotizen: ""
        )
        XCTAssertTrue(dev.istOffen)
    }

    func testDeviationIstGeschlossen() {
        let dev = DeviationData(
            id: "D2", auditId: "A1", beschreibung: "Test",
            schwere: "minor", bereich: "Küche", ifsReferenz: "",
            massnahme: "", verantwortlich: "", faellig: "2026-04-01",
            geschlossenAm: "2026-03-20", geschlossenVon: "QM",
            wirksamkeitGeprueft: false, wirksamkeitDatum: "",
            wirksamkeitNotizen: ""
        )
        XCTAssertFalse(dev.istOffen)
    }

    func testDeviationIstUeberfaellig() {
        let dev = DeviationData(
            id: "D3", auditId: "A1", beschreibung: "Alt",
            schwere: "major", bereich: "Lager", ifsReferenz: "",
            massnahme: "", verantwortlich: "", faellig: "2020-01-01",
            geschlossenAm: "", geschlossenVon: "",
            wirksamkeitGeprueft: false, wirksamkeitDatum: "",
            wirksamkeitNotizen: ""
        )
        XCTAssertTrue(dev.istUeberfaellig)
    }

    func testDeviationNichtUeberfaelligWennGeschlossen() {
        let dev = DeviationData(
            id: "D4", auditId: "A1", beschreibung: "Alt",
            schwere: "major", bereich: "Lager", ifsReferenz: "",
            massnahme: "", verantwortlich: "", faellig: "2020-01-01",
            geschlossenAm: "2020-02-01", geschlossenVon: "QM",
            wirksamkeitGeprueft: false, wirksamkeitDatum: "",
            wirksamkeitNotizen: ""
        )
        XCTAssertFalse(dev.istUeberfaellig)
    }
}
