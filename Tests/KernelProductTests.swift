//
//  KernelProductTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 1 Phase A: Tests fuer KernelProduct + KernelIngredient
//  Testet: CRUD, Suche, Kategorien, Ingredients, Display Helpers
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
@MainActor
final class KernelProductTests: XCTestCase {

    let brain = TheBrain.shared

    override func setUp() {
        super.setUp()
        brain.killTree(prefix: "^PRODUKT")
        brain.killTree(prefix: "^ZUTAT")
    }

    override func tearDown() {
        brain.killTree(prefix: "^PRODUKT")
        brain.killTree(prefix: "^ZUTAT")
        super.tearDown()
    }

    // MARK: - Helpers

    @discardableResult
    private func makeProduct(
        id: String = "P001",
        name: String = "Matjes",
        kategorie: String = "Fisch",
        allergene: String = "",
        zusatzstoffe: String = "",
        kcal: String = "",
        fett: String = "",
        zucker: String = "",
        dataSource: String = "Natur"
    ) -> KernelProduct {
        let p = KernelProduct(
            id: id, name: name, beschreibung: "Testbeschreibung",
            kategorie: kategorie, allergene: allergene,
            zusatzstoffe: zusatzstoffe, algorithmusText: "",
            kcal: kcal, fett: fett, zucker: zucker, portionen: "",
            stockQuantity: 10.0, stockUnit: "kg", dataSource: dataSource
        )
        p.save()
        return p
    }

    private func addIngredient(productID: String, index: String, name: String, menge: String, einheit: String) {
        let prefix = "^ZUTAT.\(productID).\(index)"
        brain.set("\(prefix).name", name)
        brain.set("\(prefix).menge", menge)
        brain.set("\(prefix).einheit", einheit)
    }

    // MARK: - Save & Load

    func testSaveAndLoad() {
        makeProduct(id: "P100", name: "Lachs", kategorie: "Fisch")

        let loaded = KernelProduct.load(id: "P100")
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.name, "Lachs")
        XCTAssertEqual(loaded?.kategorie, "Fisch")
        XCTAssertEqual(loaded?.stockQuantity, 10.0)
        XCTAssertEqual(loaded?.stockUnit, "kg")
        XCTAssertEqual(loaded?.dataSource, "Natur")
    }

    func testLoadNonExistent() {
        let loaded = KernelProduct.load(id: "NICHT_DA")
        XCTAssertNil(loaded)
    }

    func testSaveAllFields() {
        let p = KernelProduct(
            id: "P200", name: "Garnele", beschreibung: "Frisch",
            kategorie: "Seafood", allergene: "Krebstiere",
            zusatzstoffe: "E200", algorithmusText: "Algo1",
            kcal: "120", fett: "2.5", zucker: "0.1", portionen: "4",
            stockQuantity: 5.0, stockUnit: "Stk.", dataSource: "Lieferant"
        )
        p.save()

        let loaded = KernelProduct.load(id: "P200")!
        XCTAssertEqual(loaded.beschreibung, "Frisch")
        XCTAssertEqual(loaded.allergene, "Krebstiere")
        XCTAssertEqual(loaded.zusatzstoffe, "E200")
        XCTAssertEqual(loaded.algorithmusText, "Algo1")
        XCTAssertEqual(loaded.kcal, "120")
        XCTAssertEqual(loaded.fett, "2.5")
        XCTAssertEqual(loaded.zucker, "0.1")
        XCTAssertEqual(loaded.portionen, "4")
    }

    // MARK: - LoadAll & Sorting

    func testLoadAllSortedByName() {
        makeProduct(id: "P1", name: "Zander")
        makeProduct(id: "P2", name: "Aal")
        makeProduct(id: "P3", name: "Matjes")

        let all = KernelProduct.loadAll()
        XCTAssertEqual(all.count, 3)
        XCTAssertEqual(all[0].name, "Aal")
        XCTAssertEqual(all[1].name, "Matjes")
        XCTAssertEqual(all[2].name, "Zander")
    }

    func testLoadAllEmpty() {
        let all = KernelProduct.loadAll()
        XCTAssertTrue(all.isEmpty)
    }

    // MARK: - Search

    func testSearchByName() {
        makeProduct(id: "P1", name: "Lachs", kategorie: "Fisch")
        makeProduct(id: "P2", name: "Kartoffel", kategorie: "Gemuese")
        makeProduct(id: "P3", name: "Lachsfilet", kategorie: "Fisch")

        let results = KernelProduct.search(text: "lachs", category: "Alle")
        XCTAssertEqual(results.count, 2)
    }

    func testSearchByCategory() {
        makeProduct(id: "P1", name: "Lachs", kategorie: "Fisch")
        makeProduct(id: "P2", name: "Kartoffel", kategorie: "Gemuese")

        let results = KernelProduct.search(text: "", category: "Fisch")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].name, "Lachs")
    }

    func testSearchByNameAndCategory() {
        makeProduct(id: "P1", name: "Lachs", kategorie: "Fisch")
        makeProduct(id: "P2", name: "Lachskartoffel", kategorie: "Gemuese")

        let results = KernelProduct.search(text: "lachs", category: "Fisch")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].id, "P1")
    }

    func testSearchCaseInsensitive() {
        makeProduct(id: "P1", name: "Matjes")
        let results = KernelProduct.search(text: "MATJES", category: "Alle")
        XCTAssertEqual(results.count, 1)
    }

    func testSearchNoResults() {
        makeProduct(id: "P1", name: "Lachs")
        let results = KernelProduct.search(text: "Pizza", category: "Alle")
        XCTAssertTrue(results.isEmpty)
    }

    // MARK: - LoadByIDs

    func testLoadByIDs() {
        makeProduct(id: "P1", name: "Lachs")
        makeProduct(id: "P2", name: "Matjes")
        makeProduct(id: "P3", name: "Zander")

        let map = KernelProduct.loadByIDs(["P1", "P3"])
        XCTAssertEqual(map.count, 2)
        XCTAssertEqual(map["P1"]?.name, "Lachs")
        XCTAssertEqual(map["P3"]?.name, "Zander")
        XCTAssertNil(map["P2"])
    }

    func testLoadByIDsNonExistent() {
        let map = KernelProduct.loadByIDs(["NOPE"])
        XCTAssertTrue(map.isEmpty)
    }

    // MARK: - Categories

    func testCategories() {
        makeProduct(id: "P1", name: "Lachs", kategorie: "Fisch")
        makeProduct(id: "P2", name: "Kartoffel", kategorie: "Gemuese")
        makeProduct(id: "P3", name: "Forelle", kategorie: "Fisch")

        let cats = KernelProduct.categories()
        XCTAssertEqual(cats.count, 2)
        XCTAssertTrue(cats.contains("Fisch"))
        XCTAssertTrue(cats.contains("Gemuese"))
    }

    func testCategoriesEmpty() {
        let cats = KernelProduct.categories()
        XCTAssertTrue(cats.isEmpty)
    }

    func testCategoriesSorted() {
        makeProduct(id: "P1", kategorie: "Zucker")
        makeProduct(id: "P2", kategorie: "Aal")
        makeProduct(id: "P3", kategorie: "Mehl")

        let cats = KernelProduct.categories()
        XCTAssertEqual(cats, ["Aal", "Mehl", "Zucker"])
    }

    // MARK: - UpdateField

    func testUpdateField() {
        makeProduct(id: "P1", name: "Lachs")

        KernelProduct.updateField(id: "P1", field: "name", value: "Bio-Lachs")

        let loaded = KernelProduct.load(id: "P1")
        XCTAssertEqual(loaded?.name, "Bio-Lachs")
    }

    // MARK: - Delete

    func testDelete() {
        makeProduct(id: "P1", name: "Lachs")
        addIngredient(productID: "P1", index: "0", name: "Salz", menge: "5", einheit: "g")

        XCTAssertNotNil(KernelProduct.load(id: "P1"))

        KernelProduct.delete(id: "P1")

        XCTAssertNil(KernelProduct.load(id: "P1"))
        // Zutaten auch geloescht
        let ingredients = KernelIngredient.loadForProduct(productID: "P1")
        XCTAssertTrue(ingredients.isEmpty)
    }

    // MARK: - Ingredients

    func testIngredientsLoad() {
        makeProduct(id: "P1", name: "Suppe")
        addIngredient(productID: "P1", index: "0", name: "Salz", menge: "5", einheit: "g")
        addIngredient(productID: "P1", index: "1", name: "Pfeffer", menge: "2", einheit: "g")
        addIngredient(productID: "P1", index: "2", name: "Wasser", menge: "500", einheit: "ml")

        let product = KernelProduct.load(id: "P1")!
        let ingredients = product.ingredients
        XCTAssertEqual(ingredients.count, 3)

        let names = ingredients.map { $0.name }
        XCTAssertTrue(names.contains("Salz"))
        XCTAssertTrue(names.contains("Pfeffer"))
        XCTAssertTrue(names.contains("Wasser"))
    }

    func testIngredientsEmpty() {
        makeProduct(id: "P1", name: "Lachs")
        let ingredients = KernelProduct.load(id: "P1")!.ingredients
        XCTAssertTrue(ingredients.isEmpty)
    }

    func testIngredientsSorted() {
        makeProduct(id: "P1", name: "Suppe")
        addIngredient(productID: "P1", index: "0", name: "AAA", menge: "1", einheit: "g")
        addIngredient(productID: "P1", index: "1", name: "BBB", menge: "2", einheit: "g")

        let ingredients = KernelIngredient.loadForProduct(productID: "P1")
        XCTAssertEqual(ingredients[0].name, "AAA")
        XCTAssertEqual(ingredients[1].name, "BBB")
    }

    // MARK: - Display Helpers

    func testHasSafetyInfoWithAllergene() {
        let p = makeProduct(id: "P1", allergene: "Fisch, Milch")
        XCTAssertTrue(p.hasSafetyInfo)
    }

    func testHasSafetyInfoWithZusatzstoffe() {
        let p = makeProduct(id: "P1", zusatzstoffe: "E200")
        XCTAssertTrue(p.hasSafetyInfo)
    }

    func testHasSafetyInfoEmpty() {
        let p = makeProduct(id: "P1")
        XCTAssertFalse(p.hasSafetyInfo)
    }

    func testHasNutritionWithKcal() {
        let p = makeProduct(id: "P1", kcal: "250")
        XCTAssertTrue(p.hasNutrition)
    }

    func testHasNutritionEmpty() {
        let p = makeProduct(id: "P1")
        XCTAssertFalse(p.hasNutrition)
    }

    // MARK: - Hashable

    func testHashableById() {
        let a = KernelProduct(
            id: "SAME", name: "A", beschreibung: "", kategorie: "",
            allergene: "", zusatzstoffe: "", algorithmusText: "",
            kcal: "", fett: "", zucker: "", portionen: "",
            stockQuantity: 0, stockUnit: "", dataSource: ""
        )
        let b = KernelProduct(
            id: "SAME", name: "B", beschreibung: "", kategorie: "",
            allergene: "", zusatzstoffe: "", algorithmusText: "",
            kcal: "", fett: "", zucker: "", portionen: "",
            stockQuantity: 0, stockUnit: "", dataSource: ""
        )
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.hashValue, b.hashValue)
    }
}
