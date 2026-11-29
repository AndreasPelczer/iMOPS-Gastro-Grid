//
//  KochStammImporterTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Tests fuer den Import des Zutaten-Stamms aus "Der junge Hering" (28.11.2026).
//  Der Import wird gegen einen eigenen Ordner-Bundle gefahren, damit die Tests
//  nicht von den ausgelieferten Dateien abhaengen. Zusaetzlich prueft ein Test,
//  dass die WIRKLICH ausgelieferten Dateien lesbar sind.
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class KochStammImporterTests: XCTestCase {

    let brain = TheBrain.shared
    var ordner: URL!

    override func setUpWithError() throws {
        try super.setUpWithError()
        brain.killTree(prefix: "^PRODUKT", audit: false)
        brain.killTree(prefix: "^ZUTAT", audit: false)
        brain.killTree(prefix: "^SYS.KOCHSTAMM_VERSION", audit: false)

        ordner = FileManager.default.temporaryDirectory
            .appendingPathComponent("kochstamm-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)

        let zutaten = """
        [
         {"id":"K-W-MILCH-001","name":"Vollmilch","kategorie":"Milchprodukte","typ":"Trinkmilch",
          "allergene":"G","zusatzstoffe":"","lagerung":"kuehl","saison":"ganzjaehrig","quelle":"Buch"},
         {"id":"K-W-MEHL-001","name":"Weizenmehl","kategorie":"Grundprodukt","typ":"Grundprodukt",
          "allergene":"A","zusatzstoffe":"","lagerung":"trocken","saison":"ganzjaehrig","quelle":"Buch"},
         {"id":"K-W-BUTTER-001","name":"Butter","kategorie":"Milchprodukte","typ":"Streichfett",
          "allergene":"G","zusatzstoffe":"","lagerung":"kuehl","saison":"ganzjaehrig","quelle":"Buch"},
         {"id":"K-W-KART-001","name":"Kartoffel","kategorie":"Kartoffeln","typ":"Grundprodukt",
          "allergene":"Keine","zusatzstoffe":"","lagerung":"dunkel","saison":"ganzjaehrig","quelle":"Buch"},
         {"id":"K-W-RUCOLA","name":"Rucola","kategorie":"Salat","typ":"Grundprodukt",
          "allergene":"","zusatzstoffe":"","lagerung":"kuehl","saison":"Sommer","quelle":"zu pruefen"}
        ]
        """
        let saucen = """
        [
         {"id":"S-SC-001","name":"Bechamel","typ":"Grundsauce",
          "bestandteile":["Weizenmehl","Butter","Vollmilch"],
          "basis_roh":"Helle Mehlschwitze + Milch","verwendung":"Basis","quelle":"Buch"}
        ]
        """
        try zutaten.write(to: ordner.appendingPathComponent("Koch_Zutaten.json"),
                          atomically: true, encoding: .utf8)
        try saucen.write(to: ordner.appendingPathComponent("Koch_Grundsaucen.json"),
                         atomically: true, encoding: .utf8)
    }

    override func tearDown() {
        brain.killTree(prefix: "^PRODUKT", audit: false)
        brain.killTree(prefix: "^ZUTAT", audit: false)
        brain.killTree(prefix: "^SYS.KOCHSTAMM_VERSION", audit: false)
        if let o = ordner { try? FileManager.default.removeItem(at: o) }
        super.tearDown()
    }

    private var testBundle: Bundle {
        Bundle(path: ordner.path)!
    }

    // MARK: - Import

    func testImportLegtZutatenUndSaucenAn() {
        let (z, s) = KochStammImporter.importiere(bundle: testBundle)
        XCTAssertEqual(z, 5)
        XCTAssertEqual(s, 1)

        XCTAssertEqual(brain.get("^PRODUKT.K-W-MILCH-001.name"), "Vollmilch")
        XCTAssertEqual(brain.get("^PRODUKT.K-W-MILCH-001.allergene"), "G")
        XCTAssertEqual(brain.get("^PRODUKT.K-W-KART-001.allergene"), "Keine")
    }

    func testGrundsauceBringtIhreZutatenzeilenMit() {
        KochStammImporter.importiere(bundle: testBundle)

        let zutaten = KernelIngredient.loadForProduct(productID: "S-SC-001")
        XCTAssertEqual(zutaten.count, 3)
        XCTAssertEqual(zutaten.map(\.name), ["Weizenmehl", "Butter", "Vollmilch"])
    }

    /// Eine Grundsauce behauptet ihre Allergene NICHT — sie werden gerechnet.
    func testGrundsauceHatKeineGetippteAngabe() {
        KochStammImporter.importiere(bundle: testBundle)
        XCTAssertEqual(brain.get("^PRODUKT.S-SC-001.allergene"), "")
    }

    // MARK: - Das Ziel: der Aufroller rechnet die Sauce

    func testAufrollerRechnetBechamelAusDenZutaten() {
        KochStammImporter.importiere(bundle: testBundle)

        let e = AllergenAufrollBruecke.rolleAuf(rezeptID: "S-SC-001", schreiben: false)
        XCTAssertNotNil(e)
        XCTAssertEqual(e?.allergene, ["A", "G"], "Mehl + Butter + Milch muss A,G ergeben")
        XCTAssertTrue(e?.istVollstaendig == true, "alle drei Zutaten sind im Stamm und deklariert")
    }

    func testZutatOhneDeklarationSperrtAuchHier() {
        KochStammImporter.importiere(bundle: testBundle)
        // Rucola ist importiert, aber ohne Angabe ("zu pruefen")
        brain.set("^ZUTAT.S-SC-001.03.name", "Rucola", audit: false)

        let e = AllergenAufrollBruecke.rolleAuf(rezeptID: "S-SC-001", schreiben: false)
        XCTAssertFalse(e?.istVollstaendig == true,
                       "eine Zutat ohne Deklaration muss das Ergebnis sperren")
        XCTAssertEqual(e?.undeklarierteZutaten, ["Rucola"])
    }

    // MARK: - Nicht doppelt, nicht drueberbuegeln

    func testZweiterImportMachtNichts() {
        KochStammImporter.importiereWennNoetig(bundle: testBundle)
        XCTAssertTrue(KochStammImporter.istImportiert)

        let (z, s) = KochStammImporter.importiereWennNoetig(bundle: testBundle)
        XCTAssertEqual(z, 0)
        XCTAssertEqual(s, 0)
    }

    func testVorhandenerSatzWirdNichtUeberschrieben() {
        // Der Betrieb hat die Milch selbst gepflegt
        brain.set("^PRODUKT.K-W-MILCH-001.name", "Heumilch vom Hof", audit: false)
        brain.set("^PRODUKT.K-W-MILCH-001.allergene", "G", audit: false)

        let (z, _) = KochStammImporter.importiere(bundle: testBundle)

        XCTAssertEqual(z, 4, "der vorhandene Satz darf nicht mitgezaehlt werden")
        XCTAssertEqual(brain.get("^PRODUKT.K-W-MILCH-001.name"), "Heumilch vom Hof",
                       "was im Betrieb gepflegt wurde, hat Vorrang")
    }

    // MARK: - Die ausgelieferten Dateien muessen lesbar sein

    func testAusgelieferteDateienSindLesbar() throws {
        guard let u = Bundle.main.url(forResource: "Koch_Zutaten", withExtension: "json") else {
            throw XCTSkip("Koch_Zutaten.json nicht im Test-Host-Bundle")
        }
        let zutaten = try JSONDecoder().decode([KochZutat].self, from: Data(contentsOf: u))
        XCTAssertEqual(zutaten.count, 134)

        let codes = AllergenAufroller.gueltigeCodes
        for z in zutaten where !z.allergene.isEmpty && z.allergene != "Keine" {
            for c in z.allergene.components(separatedBy: ",") {
                XCTAssertTrue(codes.contains(c), "ungueltiger Code '\(c)' bei \(z.name)")
            }
        }

        let us = try XCTUnwrap(Bundle.main.url(forResource: "Koch_Grundsaucen", withExtension: "json"))
        let saucen = try JSONDecoder().decode([KochGrundsauce].self, from: Data(contentsOf: us))
        XCTAssertEqual(saucen.count, 20)
        XCTAssertTrue(saucen.allSatisfy { !$0.bestandteile.isEmpty }, "jede Sauce braucht Bestandteile")

        // Die Praefixe K-/S- stehen in den Daten, nicht im Code. Ohne sie koennten
        // Koch-IDs mit den 850 Bankett-Saetzen kollidieren. (Gefunden 28.11.: mein
        // Test-Fixture hatte sie vergessen und 6 Tests fielen um.)
        XCTAssertTrue(zutaten.allSatisfy { $0.id.hasPrefix("K-") }, "jede Zutat braucht das K-Praefix")
        XCTAssertTrue(saucen.allSatisfy { $0.id.hasPrefix("S-") }, "jede Sauce braucht das S-Praefix")
    }
}
