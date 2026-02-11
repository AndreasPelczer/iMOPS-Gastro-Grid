//
//  KernelLexikonEntryTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 1 Phase A: Tests fuer KernelLexikonEntry
//  Testet: CRUD, Suche, Kategorien, loadByCodes, Update
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
@MainActor
final class KernelLexikonEntryTests: XCTestCase {

    let brain = TheBrain.shared

    override func setUp() {
        super.setUp()
        brain.killTree(prefix: "^LEXIKON")
    }

    override func tearDown() {
        brain.killTree(prefix: "^LEXIKON")
        super.tearDown()
    }

    // MARK: - Helpers

    @discardableResult
    private func makeEntry(
        id: String = "L001",
        name: String = "Matjes",
        code: String = "MAT",
        kategorie: String = "Fisch",
        beschreibung: String = "Eingelegter Hering",
        details: String = ""
    ) -> KernelLexikonEntry {
        let e = KernelLexikonEntry(
            id: id, name: name, code: code,
            kategorie: kategorie, beschreibung: beschreibung, details: details
        )
        e.save()
        return e
    }

    // MARK: - Save & Load

    func testSaveAndLoad() {
        makeEntry(id: "L100", name: "Hering", code: "HER", kategorie: "Fisch")

        let loaded = KernelLexikonEntry.load(id: "L100")
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.name, "Hering")
        XCTAssertEqual(loaded?.code, "HER")
        XCTAssertEqual(loaded?.kategorie, "Fisch")
        XCTAssertEqual(loaded?.beschreibung, "Eingelegter Hering")
    }

    func testLoadNonExistent() {
        let loaded = KernelLexikonEntry.load(id: "NICHT_DA")
        XCTAssertNil(loaded)
    }

    func testSaveAllFields() {
        makeEntry(id: "L200", name: "HACCP", code: "HAC",
                  kategorie: "Hygiene", beschreibung: "Hazard Analysis",
                  details: "Detaillierte HACCP-Beschreibung")

        let loaded = KernelLexikonEntry.load(id: "L200")!
        XCTAssertEqual(loaded.name, "HACCP")
        XCTAssertEqual(loaded.code, "HAC")
        XCTAssertEqual(loaded.kategorie, "Hygiene")
        XCTAssertEqual(loaded.beschreibung, "Hazard Analysis")
        XCTAssertEqual(loaded.details, "Detaillierte HACCP-Beschreibung")
    }

    // MARK: - LoadAll & Sorting

    func testLoadAllSortedByKategorieAndName() {
        makeEntry(id: "L1", name: "Zander", kategorie: "Fisch")
        makeEntry(id: "L2", name: "Basilikum", kategorie: "Kraeuter")
        makeEntry(id: "L3", name: "Aal", kategorie: "Fisch")

        let all = KernelLexikonEntry.loadAll()
        XCTAssertEqual(all.count, 3)
        // Zuerst Fisch (Aal, Zander), dann Kraeuter (Basilikum)
        XCTAssertEqual(all[0].name, "Aal")
        XCTAssertEqual(all[1].name, "Zander")
        XCTAssertEqual(all[2].name, "Basilikum")
    }

    func testLoadAllEmpty() {
        let all = KernelLexikonEntry.loadAll()
        XCTAssertTrue(all.isEmpty)
    }

    // MARK: - Search

    func testSearchByName() {
        makeEntry(id: "L1", name: "Hering", code: "HER")
        makeEntry(id: "L2", name: "Matjes", code: "MAT")
        makeEntry(id: "L3", name: "Heringssalat", code: "HES")

        let results = KernelLexikonEntry.search(text: "hering", category: "Alle")
        XCTAssertEqual(results.count, 2)
    }

    func testSearchByCode() {
        makeEntry(id: "L1", name: "Hering", code: "HER")
        makeEntry(id: "L2", name: "Matjes", code: "MAT")

        let results = KernelLexikonEntry.search(text: "HER", category: "Alle")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].name, "Hering")
    }

    func testSearchByCategory() {
        makeEntry(id: "L1", name: "Hering", kategorie: "Fisch")
        makeEntry(id: "L2", name: "Basilikum", kategorie: "Kraeuter")

        let results = KernelLexikonEntry.search(text: "", category: "Fisch")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].name, "Hering")
    }

    func testSearchCaseInsensitive() {
        makeEntry(id: "L1", name: "Matjes")
        let results = KernelLexikonEntry.search(text: "MATJES", category: "Alle")
        XCTAssertEqual(results.count, 1)
    }

    func testSearchNoResults() {
        makeEntry(id: "L1", name: "Hering")
        let results = KernelLexikonEntry.search(text: "Pizza", category: "Alle")
        XCTAssertTrue(results.isEmpty)
    }

    func testSearchByBeschreibung() {
        makeEntry(id: "L1", name: "CCP", beschreibung: "Critical Control Point")
        makeEntry(id: "L2", name: "PRP", beschreibung: "Prerequisite Program")

        let results = KernelLexikonEntry.search(text: "critical", category: "Alle")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].name, "CCP")
    }

    // MARK: - LoadByCodes

    func testLoadByCodes() {
        makeEntry(id: "L1", name: "Hering", code: "HER")
        makeEntry(id: "L2", name: "Matjes", code: "MAT")
        makeEntry(id: "L3", name: "Lachs", code: "LAX")

        let map = KernelLexikonEntry.loadByCodes(["HER", "LAX"])
        XCTAssertEqual(map.count, 2)
        XCTAssertEqual(map["HER"]?.name, "Hering")
        XCTAssertEqual(map["LAX"]?.name, "Lachs")
        XCTAssertNil(map["MAT"])
    }

    func testLoadByCodesEmpty() {
        let map = KernelLexikonEntry.loadByCodes(["NOPE"])
        XCTAssertTrue(map.isEmpty)
    }

    // MARK: - Categories

    func testCategories() {
        makeEntry(id: "L1", kategorie: "Fisch")
        makeEntry(id: "L2", kategorie: "Kraeuter")
        makeEntry(id: "L3", kategorie: "Fisch")

        let cats = KernelLexikonEntry.categories()
        XCTAssertEqual(cats.count, 2)
        XCTAssertTrue(cats.contains("Fisch"))
        XCTAssertTrue(cats.contains("Kraeuter"))
    }

    func testCategoriesEmpty() {
        let cats = KernelLexikonEntry.categories()
        XCTAssertTrue(cats.isEmpty)
    }

    func testCategoriesSorted() {
        makeEntry(id: "L1", kategorie: "Zucker")
        makeEntry(id: "L2", kategorie: "Aal")
        makeEntry(id: "L3", kategorie: "Mehl")

        let cats = KernelLexikonEntry.categories()
        XCTAssertEqual(cats, ["Aal", "Mehl", "Zucker"])
    }

    // MARK: - Update

    func testUpdateName() {
        makeEntry(id: "L1", name: "Hering")

        KernelLexikonEntry.update(id: "L1", name: "Bismarckhering")

        let loaded = KernelLexikonEntry.load(id: "L1")
        XCTAssertEqual(loaded?.name, "Bismarckhering")
    }

    func testUpdateBeschreibung() {
        makeEntry(id: "L1", name: "CCP", beschreibung: "Alt")

        KernelLexikonEntry.update(id: "L1", beschreibung: "Neu")

        let loaded = KernelLexikonEntry.load(id: "L1")
        XCTAssertEqual(loaded?.beschreibung, "Neu")
    }

    func testUpdateDetails() {
        makeEntry(id: "L1", name: "CCP", details: "")

        KernelLexikonEntry.update(id: "L1", details: "Erweiterte Details hier")

        let loaded = KernelLexikonEntry.load(id: "L1")
        XCTAssertEqual(loaded?.details, "Erweiterte Details hier")
    }

    func testPartialUpdate() {
        makeEntry(id: "L1", name: "CCP", beschreibung: "Original")

        // Nur name aendern, beschreibung bleibt
        KernelLexikonEntry.update(id: "L1", name: "CCP2")

        let loaded = KernelLexikonEntry.load(id: "L1")
        XCTAssertEqual(loaded?.name, "CCP2")
        XCTAssertEqual(loaded?.beschreibung, "Original")
    }

    // MARK: - Delete

    func testDelete() {
        makeEntry(id: "L1", name: "Hering")
        XCTAssertNotNil(KernelLexikonEntry.load(id: "L1"))

        KernelLexikonEntry.delete(id: "L1")
        XCTAssertNil(KernelLexikonEntry.load(id: "L1"))
    }

    func testDeleteDoesNotAffectOthers() {
        makeEntry(id: "L1", name: "Hering")
        makeEntry(id: "L2", name: "Matjes")

        KernelLexikonEntry.delete(id: "L1")

        XCTAssertNil(KernelLexikonEntry.load(id: "L1"))
        XCTAssertNotNil(KernelLexikonEntry.load(id: "L2"))
    }

    // MARK: - Hashable

    func testHashableById() {
        let a = KernelLexikonEntry(id: "SAME", name: "A", code: "", kategorie: "", beschreibung: "", details: "")
        let b = KernelLexikonEntry(id: "SAME", name: "B", code: "", kategorie: "", beschreibung: "", details: "")
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.hashValue, b.hashValue)
    }
}
