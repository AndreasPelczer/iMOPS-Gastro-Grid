//
//  PRPStoreTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Phase 5: Integration Tests für PRP-Module
//  Testet: SupplierStore, CleaningStore, TemperatureStore, AllergenStore
//
//  Pattern: Store erzeugt TheBrain-Keys, Store liest sie zurück.
//  Alle Tests nutzen audit: false für TheBrain-Direktzugriff (kein Journal nötig).
//  Cleanup: killTree(prefix:) in tearDown.
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class PRPStoreTests: XCTestCase {

    let brain = TheBrain.shared

    override func tearDown() {
        brain.killTree(prefix: "^LIEFERANT", audit: false)
        brain.killTree(prefix: "^REINIGUNG", audit: false)
        brain.killTree(prefix: "^TEMPERATUR", audit: false)
        brain.killTree(prefix: "^ALLERGEN", audit: false)
        brain.killTree(prefix: "^NAV", audit: false)
        super.tearDown()
    }

    // MARK: - SupplierStore

    func testSupplierCreate() {
        let store = SupplierStore()

        // Direkt über TheBrain anlegen (wie addSupplier es tut)
        let id = "TST001"
        brain.set("^LIEFERANT.\(id).NAME", "Metro AG", audit: false)
        brain.set("^LIEFERANT.\(id).KATEGORIE", "Großhandel", audit: false)
        brain.set("^LIEFERANT.\(id).AKTIV", "true", audit: false)

        store.refresh()

        XCTAssertEqual(store.suppliers.count, 1)
        XCTAssertEqual(store.suppliers.first?.name, "Metro AG")
        XCTAssertEqual(store.suppliers.first?.kategorie, "Großhandel")
        XCTAssertTrue(store.suppliers.first?.aktiv ?? false)
    }

    func testSupplierMultiple() {
        let store = SupplierStore()

        brain.set("^LIEFERANT.S01.NAME", "Metro", audit: false)
        brain.set("^LIEFERANT.S01.AKTIV", "true", audit: false)
        brain.set("^LIEFERANT.S02.NAME", "Transgourmet", audit: false)
        brain.set("^LIEFERANT.S02.AKTIV", "true", audit: false)
        brain.set("^LIEFERANT.S03.NAME", "Chefs Culinar", audit: false)
        brain.set("^LIEFERANT.S03.AKTIV", "false", audit: false)

        store.refresh()

        XCTAssertEqual(store.suppliers.count, 3)
        let inactive = store.suppliers.filter { !$0.aktiv }
        XCTAssertEqual(inactive.count, 1)
        XCTAssertEqual(inactive.first?.name, "Chefs Culinar")
    }

    func testSupplierEvaluation() {
        let store = SupplierStore()
        let id = "EVAL01"
        let datum = "2026-02-08"

        brain.set("^LIEFERANT.\(id).NAME", "Testlieferant", audit: false)
        brain.set("^LIEFERANT.\(id).AKTIV", "true", audit: false)
        brain.set("^LIEFERANT.\(id).BEWERTUNG.\(datum).QUALITAET", 90.0, audit: false)
        brain.set("^LIEFERANT.\(id).BEWERTUNG.\(datum).LIEFERTREUE", 85.0, audit: false)
        brain.set("^LIEFERANT.\(id).BEWERTUNG.\(datum).DOKUMENTATION", 80.0, audit: false)
        brain.set("^LIEFERANT.\(id).BEWERTUNG.\(datum).COMPLIANCE", 95.0, audit: false)
        brain.set("^LIEFERANT.\(id).BEWERTUNG.\(datum).RATING", "A", audit: false)

        store.refresh()

        let evaluations = store.loadEvaluations(supplierId: id)
        XCTAssertEqual(evaluations.count, 1)
        XCTAssertEqual(evaluations.first?.qualitaet, 90.0)

        // Rating-Berechnung in EvaluationData: (90+85+80+95)/4 = 87.5 → B
        XCTAssertEqual(evaluations.first?.rating, "B")
    }

    func testSupplierEvaluationRatingA() {
        let eval = EvaluationData(
            datum: "2026-01-01",
            qualitaet: 95, liefertreue: 92, dokumentation: 90, compliance: 93,
            bewerter: "Prüfer"
        )
        // (95+92+90+93)/4 = 92.5 → A
        XCTAssertEqual(eval.rating, "A")
        XCTAssertEqual(eval.gesamt, 92.5)
    }

    func testSupplierEvaluationRatingD() {
        let eval = EvaluationData(
            datum: "2026-01-01",
            qualitaet: 40, liefertreue: 50, dokumentation: 30, compliance: 40,
            bewerter: "Prüfer"
        )
        // (40+50+30+40)/4 = 40 → D
        XCTAssertEqual(eval.rating, "D")
    }

    func testSupplierCertificateExpired() {
        let supplier = SupplierData(
            id: "X01", name: "Test", kategorie: "", kontakt: "", telefon: "",
            email: "", adresse: "", zertifikatTyp: "IFS",
            zertifikatBis: "2025-01-01", aktiv: true, notizen: "",
            letztesRating: nil
        )
        XCTAssertTrue(supplier.zertifikatAbgelaufen)
    }

    func testSupplierCertificateValid() {
        let supplier = SupplierData(
            id: "X02", name: "Test", kategorie: "", kontakt: "", telefon: "",
            email: "", adresse: "", zertifikatTyp: "Bio",
            zertifikatBis: "2027-12-31", aktiv: true, notizen: "",
            letztesRating: nil
        )
        XCTAssertFalse(supplier.zertifikatAbgelaufen)
    }

    func testSupplierCertificateEmpty() {
        let supplier = SupplierData(
            id: "X03", name: "Test", kategorie: "", kontakt: "", telefon: "",
            email: "", adresse: "", zertifikatTyp: "",
            zertifikatBis: "", aktiv: true, notizen: "",
            letztesRating: nil
        )
        XCTAssertFalse(supplier.zertifikatAbgelaufen)
    }

    func testSupplierDeactivate() {
        brain.set("^LIEFERANT.DEACT.NAME", "Deaktivierbar", audit: false)
        brain.set("^LIEFERANT.DEACT.AKTIV", "true", audit: false)

        let store = SupplierStore()
        store.refresh()
        XCTAssertTrue(store.suppliers.first?.aktiv ?? false)

        // Deaktivieren (direkt über TheBrain wie deactivateSupplier)
        brain.set("^LIEFERANT.DEACT.AKTIV", "false", audit: false)
        store.refresh()
        XCTAssertFalse(store.suppliers.first?.aktiv ?? true)
    }

    // MARK: - CleaningStore

    func testCleaningScheduleCreate() {
        let store = CleaningStore()

        brain.set("^REINIGUNG.PLAN.Kueche.FREQUENZ", "daily", audit: false)
        brain.set("^REINIGUNG.PLAN.Kueche.AKTIV", "true", audit: false)
        brain.set("^REINIGUNG.PLAN.Kueche.ZUSTAENDIG", "Harry", audit: false)

        store.refresh()

        XCTAssertEqual(store.schedules.count, 1)
        XCTAssertEqual(store.schedules.first?.bereich, "Kueche")
        XCTAssertEqual(store.schedules.first?.frequenz, "daily")
        XCTAssertTrue(store.schedules.first?.aktiv ?? false)
    }

    func testCleaningRecordToday() {
        let store = CleaningStore()
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let today = df.string(from: Date())

        brain.set("^REINIGUNG.RECORD.\(today).Kueche.VON", "Harry", audit: false)
        brain.set("^REINIGUNG.RECORD.\(today).Kueche.METHODE", "Desinfektion", audit: false)
        brain.set("^REINIGUNG.RECORD.\(today).Kueche.GEPRUEFT", "false", audit: false)

        store.refresh()

        XCTAssertEqual(store.todayRecords.count, 1)
        XCTAssertEqual(store.todayRecords.first?.bereich, "Kueche")
        XCTAssertEqual(store.todayRecords.first?.methode, "Desinfektion")
        XCTAssertFalse(store.todayRecords.first?.geprueft ?? true)
    }

    func testCleaningVerification() {
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let today = df.string(from: Date())

        brain.set("^REINIGUNG.RECORD.\(today).Lager.VON", "Harry", audit: false)
        brain.set("^REINIGUNG.RECORD.\(today).Lager.GEPRUEFT", "false", audit: false)

        // Verifizierung simulieren
        brain.set("^REINIGUNG.RECORD.\(today).Lager.GEPRUEFT", "true", audit: false)
        brain.set("^REINIGUNG.RECORD.\(today).Lager.PRUEFER", "Chef", audit: false)

        let store = CleaningStore()
        store.refresh()

        XCTAssertTrue(store.todayRecords.first?.geprueft ?? false)
        XCTAssertEqual(store.todayRecords.first?.pruefer, "Chef")
    }

    func testCleaningDueToday() {
        let store = CleaningStore()

        // Plan anlegen
        brain.set("^REINIGUNG.PLAN.Kueche.FREQUENZ", "daily", audit: false)
        brain.set("^REINIGUNG.PLAN.Kueche.AKTIV", "true", audit: false)
        brain.set("^REINIGUNG.PLAN.Lager.FREQUENZ", "daily", audit: false)
        brain.set("^REINIGUNG.PLAN.Lager.AKTIV", "true", audit: false)

        // Nur Küche erledigt
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let today = df.string(from: Date())
        brain.set("^REINIGUNG.RECORD.\(today).Kueche.VON", "Harry", audit: false)

        store.refresh()

        // Lager noch fällig
        XCTAssertEqual(store.dueToday.count, 1)
        XCTAssertEqual(store.dueToday.first?.bereich, "Lager")
    }

    func testCleaningInactiveScheduleNotDue() {
        let store = CleaningStore()

        brain.set("^REINIGUNG.PLAN.Toilette.FREQUENZ", "daily", audit: false)
        brain.set("^REINIGUNG.PLAN.Toilette.AKTIV", "false", audit: false)

        store.refresh()

        // Inaktiver Plan ist nie fällig
        XCTAssertEqual(store.dueToday.count, 0)
    }

    // MARK: - TemperatureStore

    func testTemperatureReadingToday() {
        let store = TemperatureStore()
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let today = df.string(from: Date())
        let id = "TMP001"

        brain.set("^TEMPERATUR.\(today).\(id).ORT", "Kühlraum 1", audit: false)
        brain.set("^TEMPERATUR.\(today).\(id).TYP", "kuehlung", audit: false)
        brain.set("^TEMPERATUR.\(today).\(id).WERT", 4.5, audit: false)
        brain.set("^TEMPERATUR.\(today).\(id).GRENZWERT", 7.0, audit: false)
        brain.set("^TEMPERATUR.\(today).\(id).OK", "true", audit: false)
        brain.set("^TEMPERATUR.\(today).\(id).ZEIT", ISO8601DateFormatter().string(from: Date()), audit: false)

        store.refresh()

        XCTAssertEqual(store.todayReadings.count, 1)
        XCTAssertEqual(store.todayReadings.first?.ort, "Kühlraum 1")
        XCTAssertEqual(store.todayReadings.first?.wert, 4.5)
        XCTAssertTrue(store.todayReadings.first?.ok ?? false)
    }

    func testTemperatureAbweichungCount() {
        let store = TemperatureStore()
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withFullDate]
        let today = df.string(from: Date())

        // 2 OK, 1 Abweichung
        brain.set("^TEMPERATUR.\(today).OK1.ORT", "Kühlraum 1", audit: false)
        brain.set("^TEMPERATUR.\(today).OK1.OK", "true", audit: false)
        brain.set("^TEMPERATUR.\(today).OK1.ZEIT", "T1", audit: false)

        brain.set("^TEMPERATUR.\(today).OK2.ORT", "Kühlraum 2", audit: false)
        brain.set("^TEMPERATUR.\(today).OK2.OK", "true", audit: false)
        brain.set("^TEMPERATUR.\(today).OK2.ZEIT", "T2", audit: false)

        brain.set("^TEMPERATUR.\(today).FAIL1.ORT", "Theke", audit: false)
        brain.set("^TEMPERATUR.\(today).FAIL1.OK", "false", audit: false)
        brain.set("^TEMPERATUR.\(today).FAIL1.ZEIT", "T3", audit: false)

        store.refresh()

        XCTAssertEqual(store.todayReadings.count, 3)
        XCTAssertEqual(store.abweichungenHeute, 1)
    }

    func testTemperatureTypLabel() {
        let reading = TemperatureReading(
            id: "X", datum: "2026-02-08", ort: "Herd",
            typ: "kern", wert: 75.0, grenzwert: 72.0,
            ok: true, zeit: "", gemessenVon: "", massnahme: ""
        )
        XCTAssertEqual(reading.typLabel, "Kerntemperatur")

        let cooling = TemperatureReading(
            id: "Y", datum: "2026-02-08", ort: "Kühlraum",
            typ: "kuehlung", wert: 5.0, grenzwert: 7.0,
            ok: true, zeit: "", gemessenVon: "", massnahme: ""
        )
        XCTAssertEqual(cooling.typLabel, "Kühlung")
    }

    func testTemperatureRecentLimited() {
        let store = TemperatureStore()

        // 35 Messungen anlegen (Limit ist 30)
        for i in 1...35 {
            let datum = "2026-01-\(String(format: "%02d", min(i, 28)))"
            let id = String(format: "R%03d", i)
            brain.set("^TEMPERATUR.\(datum).\(id).ORT", "Kühlraum", audit: false)
            brain.set("^TEMPERATUR.\(datum).\(id).ZEIT", "T\(i)", audit: false)
        }

        store.refresh()

        XCTAssertLessThanOrEqual(store.recentReadings.count, 30)
    }

    // MARK: - AllergenStore

    func testAllergenRezeptCreate() {
        let store = AllergenStore()

        brain.set("^ALLERGEN.REZEPT.R01.NAME", "Wiener Schnitzel", audit: false)
        brain.set("^ALLERGEN.REZEPT.R01.ENTHAELT", "A,C,G", audit: false)
        brain.set("^ALLERGEN.REZEPT.R01.KREUZ", "D", audit: false)

        store.refresh()

        XCTAssertEqual(store.rezepte.count, 1)
        XCTAssertEqual(store.rezepte.first?.name, "Wiener Schnitzel")
        XCTAssertEqual(store.rezepte.first?.enthaelt, ["A", "C", "G"])
        XCTAssertEqual(store.rezepte.first?.kreuzkontamination, ["D"])
    }

    func testAllergenMultipleRezepte() {
        let store = AllergenStore()

        brain.set("^ALLERGEN.REZEPT.A01.NAME", "Caesar Salad", audit: false)
        brain.set("^ALLERGEN.REZEPT.A01.ENTHAELT", "A,C,D,G", audit: false)

        brain.set("^ALLERGEN.REZEPT.A02.NAME", "Tomatensuppe", audit: false)
        brain.set("^ALLERGEN.REZEPT.A02.ENTHAELT", "I", audit: false)

        brain.set("^ALLERGEN.REZEPT.A03.NAME", "Hummus", audit: false)
        brain.set("^ALLERGEN.REZEPT.A03.ENTHAELT", "K", audit: false)

        store.refresh()

        XCTAssertEqual(store.rezepte.count, 3)
        // Sortiert nach Name
        XCTAssertEqual(store.rezepte.first?.name, "Caesar Salad")
    }

    func testAllergenEmptyCodes() {
        let store = AllergenStore()

        brain.set("^ALLERGEN.REZEPT.EMPTY.NAME", "Wasser", audit: false)
        brain.set("^ALLERGEN.REZEPT.EMPTY.ENTHAELT", "", audit: false)
        brain.set("^ALLERGEN.REZEPT.EMPTY.KREUZ", "", audit: false)

        store.refresh()

        XCTAssertEqual(store.rezepte.first?.enthaelt, [])
        XCTAssertEqual(store.rezepte.first?.kreuzkontamination, [])
    }

    func testAllergenAllEU14() {
        // Prüfe dass alle 14 EU-Allergene verfügbar sind
        XCTAssertEqual(Allergen.allCases.count, 14)

        let codes = Allergen.allCases.map { $0.rawValue }
        XCTAssertTrue(codes.contains("A"))  // Glutenhaltiges Getreide
        XCTAssertTrue(codes.contains("B"))  // Krebstiere
        XCTAssertTrue(codes.contains("C"))  // Eier
        XCTAssertTrue(codes.contains("D"))  // Fisch
        XCTAssertTrue(codes.contains("E"))  // Erdnüsse
        XCTAssertTrue(codes.contains("F"))  // Soja
        XCTAssertTrue(codes.contains("G"))  // Milch/Laktose
        XCTAssertTrue(codes.contains("H"))  // Schalenfrüchte
        XCTAssertTrue(codes.contains("I"))  // Sellerie
        XCTAssertTrue(codes.contains("J"))  // Senf
        XCTAssertTrue(codes.contains("K"))  // Sesam
        XCTAssertTrue(codes.contains("L"))  // Schwefeldioxid/Sulfite
        XCTAssertTrue(codes.contains("M"))  // Lupinen
        XCTAssertTrue(codes.contains("N"))  // Weichtiere
    }

    func testAllergenCodable() {
        // EU-14 Allergen muss Codable sein (für Export)
        let allergen = Allergen.A
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        guard let data = try? encoder.encode(allergen),
              let decoded = try? decoder.decode(Allergen.self, from: data) else {
            XCTFail("Allergen Codable roundtrip failed")
            return
        }
        XCTAssertEqual(decoded, allergen)
    }
}
