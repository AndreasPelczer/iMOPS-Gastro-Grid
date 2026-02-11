//
//  KernelLexikonEntryTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 1 Phase A: Tests für KernelLexikonEntry
//  Testet: CRUD, Suche, Kategorien
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class KernelLexikonEntryTests: XCTestCase {

    let brain = TheBrain.shared

    override func setUp() {
        super.setUp()
        brain.killTree(prefix: "^LEXIKON", audit: false)
    }

    override func tearDown() {
        brain.killTree(prefix: "^LEXIKON", audit: false)
        super.tearDown()
    }

    // MARK: - Helpers

    @discardableResult
    private func createEntry(
        id: String = UUID().uuidString,
        name: String,
        code: String = "",
        kategorie: String = "",
        beschreibung: String = "",
        details: String = ""
    ) -> KernelLexikonEntry {
        let entry = KernelLexikonEntry(
            id: id,
            name: name,
            code: code,
            kategorie: kategorie,
            beschreibung: beschreibung,
            details: details
        )
        entry.save()
        return entry
    }

    // MARK: - Load / Save

    func testSaveAndLoad() {
        let entry = createEntry(
            id: "LEX-1",
            name: "Blanchierer",
            code: "BL-001",
            kategorie: "Geräte",
            beschreibung: "Zum Blanchieren von Gemüse",
            details: "Max 95°C"
        )

        let loaded = KernelLexikonEntry.load(id: "LEX-1")
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.name, entry.name)
        XCTAssertEqual(loaded?.code, entry.code)
        XCTAssertEqual(loaded?.kategorie, entry.kategorie)
        XCTAssertEqual(loaded?.beschreibung, entry.beschreibung)
        XCTAssertEqual(loaded?.details, entry.details)
    }

    func testLoadNonExistent() {
        let loaded = KernelLexikonEntry.load(id: "DOES-NOT-EXIST")
        XCTAssertNil(loaded)
    }

    func testLoadAll() {
        createEntry(name: "Alpha", kategorie: "A")
        createEntry(name: "Beta", kategorie: "B")
        createEntry(name: "Gamma", kategorie: "A")

        let all = KernelLexikonEntry.loadAll()
        XCTAssertEqual(all.count, 3)
    }

    // MARK: - Update

    func testUpdate() {
        createEntry(id: "LEX-U", name: "Original", beschreibung: "Alt")

        KernelLexikonEntry.update(id: "LEX-U", name: "Geändert", beschreibung: "Neu")

        let loaded = KernelLexikonEntry.load(id: "LEX-U")
        XCTAssertEqual(loaded?.name, "Geändert")
        XCTAssertEqual(loaded?.beschreibung, "Neu")
    }

    // MARK: - Delete

    func testDelete() {
        createEntry(id: "LEX-D", name: "ZuLöschen")
        XCTAssertNotNil(KernelLexikonEntry.load(id: "LEX-D"))

        KernelLexikonEntry.delete(id: "LEX-D")
        XCTAssertNil(KernelLexikonEntry.load(id: "LEX-D"))
    }

    // MARK: - Search

    func testSearchByName() {
        let vorher = KernelLexikonEntry.search(text: "blanch", category: "Alle").count

        createEntry(name: "Blanchierer", code: "BL-001", kategorie: "Geräte")
        createEntry(name: "Blanchierkorb", code: "BK-001", kategorie: "Zubehör")

        let results = KernelLexikonEntry.search(text: "blanch", category: "Alle")
        XCTAssertEqual(results.count, vorher + 2)
    }

    func testSearchByCode() {
        let vorher = KernelLexikonEntry.search(text: "BL-001", category: "Alle").count

        createEntry(name: "Blanchierer", code: "BL-001", kategorie: "Geräte")
        createEntry(name: "Schneider", code: "SC-001", kategorie: "Geräte")

        let results = KernelLexikonEntry.search(text: "BL-001", category: "Alle")
        XCTAssertEqual(results.count, vorher + 1)
    }

    func testSearchByCategory() {
        createEntry(name: "Blanchierer", kategorie: "Geräte")
        createEntry(name: "Basilikum", kategorie: "Kräuter")
        createEntry(name: "Schneider", kategorie: "Geräte")

        let results = KernelLexikonEntry.search(text: "", category: "Geräte")
        XCTAssertEqual(results.count, 2)
    }

    func testSearchEmptyQuery() {
        createEntry(name: "A", kategorie: "X")
        createEntry(name: "B", kategorie: "Y")

        let results = KernelLexikonEntry.search(text: "", category: "Alle")
        XCTAssertEqual(results.count, 2)
    }

    // MARK: - Categories

    func testCategories() {
        createEntry(name: "A", kategorie: "Geräte")
        createEntry(name: "B", kategorie: "Kräuter")
        createEntry(name: "C", kategorie: "Geräte")

        let cats = KernelLexikonEntry.categories()
        XCTAssertEqual(cats.count, 2)
        XCTAssertTrue(cats.contains("Geräte"))
        XCTAssertTrue(cats.contains("Kräuter"))
    }

    // MARK: - loadByCodes

    func testLoadByCodes() {
        createEntry(name: "Blanchierer", code: "BL-001")
        createEntry(name: "Schneider", code: "SC-001")
        createEntry(name: "Mixer", code: "MX-001")

        let map = KernelLexikonEntry.loadByCodes(["BL-001", "MX-001"])
        XCTAssertEqual(map.count, 2)
        XCTAssertNotNil(map["BL-001"])
        XCTAssertNotNil(map["MX-001"])
        XCTAssertNil(map["SC-001"])
    }
}
