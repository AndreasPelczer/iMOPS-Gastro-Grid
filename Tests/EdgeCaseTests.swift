//
//  EdgeCaseTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Phase 5: Edge Case Tests
//  Testet: Sonderzeichen, leere Daten, Umlaute, große Datenmengen,
//  Key-Schema-Integrität, Grenzwerte
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class EdgeCaseTests: XCTestCase {

    let brain = TheBrain.shared

    override func tearDown() {
        brain.killTree(prefix: "^TEST", audit: false)
        brain.killTree(prefix: "^LIEFERANT", audit: false)
        brain.killTree(prefix: "^REINIGUNG", audit: false)
        brain.killTree(prefix: "^TEMPERATUR", audit: false)
        brain.killTree(prefix: "^ALLERGEN", audit: false)
        super.tearDown()
    }

    // MARK: - Sonderzeichen & Umlaute

    func testGermanUmlautsInValues() {
        brain.set("^TEST.UMLAUT", "Kühlschränke & Öfen — überhitzt", audit: false)
        let result: String? = brain.get("^TEST.UMLAUT")
        XCTAssertEqual(result, "Kühlschränke & Öfen — überhitzt")
    }

    func testSpecialCharsInSupplierName() {
        brain.set("^LIEFERANT.SC1.NAME", "Müller's Fisch & Meer GmbH", audit: false)
        brain.set("^LIEFERANT.SC1.AKTIV", "true", audit: false)

        let store = SupplierStore()
        store.refresh()

        XCTAssertEqual(store.suppliers.first?.name, "Müller's Fisch & Meer GmbH")
    }

    func testEmojiInValues() {
        brain.set("^TEST.EMOJI", "Status: ✅ Fertig 🍳", audit: false)
        let result: String? = brain.get("^TEST.EMOJI")
        XCTAssertEqual(result, "Status: ✅ Fertig 🍳")
    }

    func testLongStringValue() {
        let longStr = String(repeating: "Reinigungsprotokoll. ", count: 100)
        brain.set("^TEST.LONGSTR", longStr, audit: false)
        let result: String? = brain.get("^TEST.LONGSTR")
        XCTAssertEqual(result, longStr)
    }

    // MARK: - Leere Daten

    func testEmptyStringValue() {
        brain.set("^TEST.EMPTY", "", audit: false)
        let result: String? = brain.get("^TEST.EMPTY")
        XCTAssertEqual(result, "")
    }

    func testSupplierWithMinimalData() {
        // Nur NAME gesetzt, alles andere fehlt
        brain.set("^LIEFERANT.MIN.NAME", "Minimal", audit: false)

        let store = SupplierStore()
        store.refresh()

        XCTAssertEqual(store.suppliers.count, 1)
        let s = store.suppliers.first!
        XCTAssertEqual(s.name, "Minimal")
        XCTAssertEqual(s.kategorie, "")
        XCTAssertEqual(s.kontakt, "")
        XCTAssertFalse(s.aktiv) // AKTIV not set → "true" check fails → false
        XCTAssertNil(s.letztesRating)
    }

    func testAllergenWithNoAllergens() {
        brain.set("^ALLERGEN.REZEPT.NONE.NAME", "Wasser pur", audit: false)
        brain.set("^ALLERGEN.REZEPT.NONE.ENTHAELT", "", audit: false)

        let store = AllergenStore()
        store.refresh()

        XCTAssertEqual(store.rezepte.first?.enthaelt, [])
    }

    func testTemperatureWithMissingFields() {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let today = df.string(from: Date())

        // Nur ORT gesetzt, Rest fehlt
        brain.set("^TEMPERATUR.\(today).MISS.ORT", "Kühlraum", audit: false)

        let store = TemperatureStore()
        store.refresh()

        XCTAssertEqual(store.todayReadings.count, 1)
        let r = store.todayReadings.first!
        XCTAssertEqual(r.ort, "Kühlraum")
        XCTAssertEqual(r.typ, "kuehlung") // Default
        XCTAssertEqual(r.wert, 0)         // Default
        XCTAssertFalse(r.ok)              // nil → "true" check fails → false
    }

    // MARK: - Key-Schema Integrität

    func testKeyPrefixIsolation() {
        // ^LIEFERANT und ^ALLERGEN dürfen sich nicht überschneiden
        brain.set("^LIEFERANT.ISO.NAME", "Test Supplier", audit: false)
        brain.set("^ALLERGEN.REZEPT.ISO.NAME", "Test Rezept", audit: false)

        let liefKeys = brain.keys(prefix: "^LIEFERANT.")
        let allergKeys = brain.keys(prefix: "^ALLERGEN.")

        XCTAssertTrue(liefKeys.allSatisfy { $0.hasPrefix("^LIEFERANT.") })
        XCTAssertTrue(allergKeys.allSatisfy { $0.hasPrefix("^ALLERGEN.") })
        XCTAssertFalse(liefKeys.contains(where: { $0.hasPrefix("^ALLERGEN.") }))
    }

    func testKillTreeIsolation() {
        brain.set("^LIEFERANT.DEL.NAME", "Delete Me", audit: false)
        brain.set("^REINIGUNG.PLAN.Keep.FREQUENZ", "daily", audit: false)

        brain.killTree(prefix: "^LIEFERANT", audit: false)

        // Lieferant weg
        XCTAssertNil(brain.get("^LIEFERANT.DEL.NAME") as String?)
        // Reinigung noch da
        XCTAssertEqual(brain.get("^REINIGUNG.PLAN.Keep.FREQUENZ") as String?, "daily")
    }

    // MARK: - Grenzwerte

    func testTemperatureExtremeValues() {
        // Extrem kalt
        let cold = KernelValidator.validateTemperature(-40.0, maxAllowed: 7.0)
        switch cold {
        case .success: break
        case .failure: XCTFail("-40°C should be valid for cooling")
        }

        // Extrem heiß (Kern)
        let hot = KernelValidator.validateCoreTemperature(200.0, minRequired: 72.0)
        switch hot {
        case .success: break
        case .failure: XCTFail("200°C core should be valid")
        }
    }

    func testTemperatureAtZero() {
        let result = KernelValidator.validateTemperature(0.0, maxAllowed: 7.0)
        switch result {
        case .success: break
        case .failure: XCTFail("0°C should be valid for cooling")
        }
    }

    func testEvaluationRatingBoundaries() {
        // 90.0 = A (grenze)
        let evalA = EvaluationData(
            datum: "2026-01-01",
            qualitaet: 90, liefertreue: 90, dokumentation: 90, compliance: 90,
            bewerter: "Test"
        )
        XCTAssertEqual(evalA.rating, "A")

        // 89.99... = B
        let evalB = EvaluationData(
            datum: "2026-01-01",
            qualitaet: 89, liefertreue: 90, dokumentation: 89, compliance: 90,
            bewerter: "Test"
        )
        // (89+90+89+90)/4 = 89.5 → B
        XCTAssertEqual(evalB.rating, "B")

        // 75.0 = B (grenze)
        let evalB2 = EvaluationData(
            datum: "2026-01-01",
            qualitaet: 75, liefertreue: 75, dokumentation: 75, compliance: 75,
            bewerter: "Test"
        )
        XCTAssertEqual(evalB2.rating, "B")

        // 74.x = C
        let evalC = EvaluationData(
            datum: "2026-01-01",
            qualitaet: 74, liefertreue: 74, dokumentation: 74, compliance: 74,
            bewerter: "Test"
        )
        XCTAssertEqual(evalC.rating, "C")

        // 60.0 = C (grenze)
        let evalC2 = EvaluationData(
            datum: "2026-01-01",
            qualitaet: 60, liefertreue: 60, dokumentation: 60, compliance: 60,
            bewerter: "Test"
        )
        XCTAssertEqual(evalC2.rating, "C")

        // 59.x = D
        let evalD = EvaluationData(
            datum: "2026-01-01",
            qualitaet: 59, liefertreue: 59, dokumentation: 59, compliance: 59,
            bewerter: "Test"
        )
        XCTAssertEqual(evalD.rating, "D")
    }

    // MARK: - Concurrent-Style Access (Sequentiell simuliert)

    func testRapidSetGet() {
        // Viele schnelle SET/GET-Zyklen
        for i in 0..<100 {
            brain.set("^TEST.RAPID.\(i)", "val_\(i)", audit: false)
        }

        for i in 0..<100 {
            let result: String? = brain.get("^TEST.RAPID.\(i)")
            XCTAssertEqual(result, "val_\(i)")
        }
    }

    func testKeyCountAfterBulkInsert() {
        for i in 0..<50 {
            brain.set("^TEST.BULK.\(String(format: "%03d", i)).VALUE", "data", audit: false)
        }

        let keys = brain.keys(prefix: "^TEST.BULK.")
        XCTAssertEqual(keys.count, 50)
    }

    func testOverwriteDoesNotDuplicate() {
        brain.set("^TEST.OVERWRITE.KEY", "first", audit: false)
        brain.set("^TEST.OVERWRITE.KEY", "second", audit: false)
        brain.set("^TEST.OVERWRITE.KEY", "third", audit: false)

        let keys = brain.keys(prefix: "^TEST.OVERWRITE.")
        XCTAssertEqual(keys.count, 1)

        let value: String? = brain.get("^TEST.OVERWRITE.KEY")
        XCTAssertEqual(value, "third")
    }

    // MARK: - Cleaning Store Edge Cases

    func testCleaningRecordWithAllFields() {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let today = df.string(from: Date())
        let p = "^REINIGUNG.RECORD.\(today).Spuelkueche"

        brain.set("\(p).VON", "Harry", audit: false)
        brain.set("\(p).METHODE", "Grundreinigung", audit: false)
        brain.set("\(p).MITTEL", "Ecolab Oasis Pro 20", audit: false)
        brain.set("\(p).GEPRUEFT", "true", audit: false)
        brain.set("\(p).PRUEFER", "Andreas", audit: false)
        brain.set("\(p).PRUEFZEIT", "2026-02-08T14:30:00Z", audit: false)
        brain.set("\(p).NOTIZEN", "Fettfang extra gereinigt", audit: false)

        let store = CleaningStore()
        store.refresh()

        let record = store.todayRecords.first
        XCTAssertNotNil(record)
        XCTAssertEqual(record?.von, "Harry")
        XCTAssertEqual(record?.methode, "Grundreinigung")
        XCTAssertEqual(record?.mittel, "Ecolab Oasis Pro 20")
        XCTAssertTrue(record?.geprueft ?? false)
        XCTAssertEqual(record?.pruefer, "Andreas")
        XCTAssertEqual(record?.notizen, "Fettfang extra gereinigt")
    }
}
