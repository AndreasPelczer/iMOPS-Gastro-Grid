//
//  TheBrainTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Phase 5: Unit Tests für TheBrain (Kernel)
//  Testet: CRUD, keys(prefix:), killTree, Pfad-Validierung, Datentypen
//
//  Hinweis: TheBrain.shared ist ein Singleton.
//  Tests nutzen audit: false um Journal/AuditTrail-Abhängigkeit zu vermeiden.
//  Jeder Test räumt seine Keys via killTree auf (tearDown).
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class TheBrainTests: XCTestCase {

    let brain = TheBrain.shared

    override func tearDown() {
        // Test-Namespace aufräumen
        brain.killTree(prefix: "^TEST", audit: false)
        super.tearDown()
    }

    // MARK: - SET / GET

    func testSetAndGet() {
        brain.set("^TEST.VALUE", "Hello", audit: false)
        let result: String? = brain.get("^TEST.VALUE")
        XCTAssertEqual(result, "Hello")
    }

    func testSetOverwrite() {
        brain.set("^TEST.OVER", "First", audit: false)
        brain.set("^TEST.OVER", "Second", audit: false)
        let result: String? = brain.get("^TEST.OVER")
        XCTAssertEqual(result, "Second")
    }

    func testGetNonExistent() {
        let result: String? = brain.get("^TEST.DOES.NOT.EXIST")
        XCTAssertNil(result)
    }

    func testGetWrongType() {
        brain.set("^TEST.INT_VAL", 42, audit: false)
        // Abfrage als String sollte nil ergeben (Typ-Mismatch)
        let result: String? = brain.get("^TEST.INT_VAL")
        XCTAssertNil(result)
    }

    // MARK: - KILL

    func testKill() {
        brain.set("^TEST.TO_DELETE", "value", audit: false)
        brain.kill("^TEST.TO_DELETE", audit: false)
        let result: String? = brain.get("^TEST.TO_DELETE")
        XCTAssertNil(result)
    }

    func testKillNonExistent() {
        // Sollte nicht crashen
        brain.kill("^TEST.NEVER.EXISTED", audit: false)
    }

    // MARK: - KILLTREE

    func testKillTree() {
        brain.set("^TEST.TREE.A", "1", audit: false)
        brain.set("^TEST.TREE.B", "2", audit: false)
        brain.set("^TEST.TREE.C.NESTED", "3", audit: false)
        brain.set("^TEST.OTHER", "keep", audit: false)

        brain.killTree(prefix: "^TEST.TREE", audit: false)

        XCTAssertNil(brain.get("^TEST.TREE.A") as String?)
        XCTAssertNil(brain.get("^TEST.TREE.B") as String?)
        XCTAssertNil(brain.get("^TEST.TREE.C.NESTED") as String?)

        // ^TEST.OTHER sollte noch da sein
        let kept: String? = brain.get("^TEST.OTHER")
        XCTAssertEqual(kept, "keep")
    }

    // MARK: - keys(prefix:)

    func testKeysWithPrefix() {
        brain.set("^TEST.QUERY.A.NAME", "Alpha", audit: false)
        brain.set("^TEST.QUERY.B.NAME", "Beta", audit: false)
        brain.set("^TEST.QUERY.C.NAME", "Gamma", audit: false)
        brain.set("^TEST.OTHER.X", "unrelated", audit: false)

        let results = brain.keys(prefix: "^TEST.QUERY.")
        XCTAssertEqual(results.count, 3)
        XCTAssertTrue(results.allSatisfy { $0.hasPrefix("^TEST.QUERY.") })
    }

    func testKeysWithPrefixFiltered() {
        brain.set("^TEST.LIEF.001.NAME", "Metro", audit: false)
        brain.set("^TEST.LIEF.001.KAT", "Großhandel", audit: false)
        brain.set("^TEST.LIEF.002.NAME", "Transgourmet", audit: false)
        brain.set("^TEST.LIEF.002.KAT", "Großhandel", audit: false)

        let nameKeys = brain.keys(prefix: "^TEST.LIEF.")
            .filter { $0.hasSuffix(".NAME") }
        XCTAssertEqual(nameKeys.count, 2)
    }

    func testKeysNoMatch() {
        let results = brain.keys(prefix: "^TEST.NONEXISTENT.")
        XCTAssertTrue(results.isEmpty)
    }

    func testKeysSorted() {
        brain.set("^TEST.SORT.C", "3", audit: false)
        brain.set("^TEST.SORT.A", "1", audit: false)
        brain.set("^TEST.SORT.B", "2", audit: false)

        let results = brain.keys(prefix: "^TEST.SORT.")
        XCTAssertEqual(results, ["^TEST.SORT.A", "^TEST.SORT.B", "^TEST.SORT.C"])
    }

    // MARK: - Pfad-Validierung

    func testInvalidPathEmpty() {
        // SET mit leerem Pfad sollte ignoriert werden (kein Crash)
        brain.set("", "test", audit: false)
        // Kein Crash = Erfolg
    }

    func testInvalidPathNoPrefix() {
        brain.set("NO.PREFIX", "test", audit: false)
        let result: String? = brain.get("NO.PREFIX")
        // Sollte nicht gesetzt worden sein (Validator lehnt ab)
        XCTAssertNil(result)
    }

    func testInvalidPathWithSpaces() {
        brain.set("^INVALID PATH", "test", audit: false)
        let result: String? = brain.get("^INVALID PATH")
        XCTAssertNil(result)
    }

    func testValidPathAccepted() {
        let result = KernelValidator.validatePath("^VALID.PATH.HERE")
        switch result {
        case .success: break // OK
        case .failure(let v): XCTFail("Valid path rejected: \(v.reason)")
        }
    }

    func testInvalidPathRejected() {
        let result = KernelValidator.validatePath("NO_CARET")
        switch result {
        case .success: XCTFail("Invalid path accepted")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-R01")
        }
    }

    // MARK: - Datentypen

    func testStoreString() {
        brain.set("^TEST.TYPE.STR", "text", audit: false)
        let result: String? = brain.get("^TEST.TYPE.STR")
        XCTAssertEqual(result, "text")
    }

    func testStoreInt() {
        brain.set("^TEST.TYPE.INT", 42, audit: false)
        let result: Int? = brain.get("^TEST.TYPE.INT")
        XCTAssertEqual(result, 42)
    }

    func testStoreDouble() {
        brain.set("^TEST.TYPE.DBL", 3.14, audit: false)
        let result: Double? = brain.get("^TEST.TYPE.DBL")
        XCTAssertNotNil(result)
        XCTAssertEqual(result!, 3.14, accuracy: 0.001)
    }

    func testStoreBool() {
        brain.set("^TEST.TYPE.BOOL", true, audit: false)
        // TheBrain speichert als Any, nicht als "true"/"false" String
        // Bool-Zugriff hängt davon ab, was gespeichert wurde
        let result: Bool? = brain.get("^TEST.TYPE.BOOL")
        XCTAssertEqual(result, true)
    }

    func testStoreSpecialCharacters() {
        let value = "Spätzle mit Käse & Röstzwiebeln — lecker!"
        brain.set("^TEST.TYPE.SPECIAL", value, audit: false)
        let result: String? = brain.get("^TEST.TYPE.SPECIAL")
        XCTAssertEqual(result, value)
    }

    func testStoreUnicode() {
        brain.set("^TEST.TYPE.UNICODE", "Status: ✓ Prüfung bestanden", audit: false)
        let result: String? = brain.get("^TEST.TYPE.UNICODE")
        XCTAssertEqual(result, "Status: ✓ Prüfung bestanden")
    }

    // MARK: - allKeys

    func testAllKeysContainsSetKeys() {
        brain.set("^TEST.ALLKEYS.A", "1", audit: false)
        brain.set("^TEST.ALLKEYS.B", "2", audit: false)

        let all = brain.allKeys()
        XCTAssertTrue(all.contains("^TEST.ALLKEYS.A"))
        XCTAssertTrue(all.contains("^TEST.ALLKEYS.B"))
    }

    // MARK: - killTree mit Punkt am Ende (Fix 28.11.2026)

    /// BrainPath.task(id, "") liefert "^TASK.{id}." — mit Punkt am Ende.
    /// Vorher suchte killTree dann nach "..", loeschte nichts, und
    /// TaskRepository.completeTask / KernelBridge.removeJob liefen leer.
    func testKillTreeVertraegtPunktAmEnde() {
        brain.set("^TEST.PUNKT.TITLE", "Kartoffelpuffer", audit: false)
        brain.set("^TEST.PUNKT.STATUS", "OPEN", audit: false)

        brain.killTree(prefix: "^TEST.PUNKT.", audit: false)

        XCTAssertNil(brain.get("^TEST.PUNKT.TITLE") as String?)
        XCTAssertNil(brain.get("^TEST.PUNKT.STATUS") as String?)
    }

    func testKillTreeVertraegtMehrerePunkte() {
        brain.set("^TEST.MEHRPUNKT.A", "1", audit: false)
        brain.killTree(prefix: "^TEST.MEHRPUNKT...", audit: false)
        XCTAssertNil(brain.get("^TEST.MEHRPUNKT.A") as String?)
    }

    /// Die Praezision von Phase A muss erhalten bleiben:
    /// ^TEST.AB darf NICHT ^TEST.ABC loeschen.
    func testKillTreeBleibtPraezise() {
        brain.set("^TEST.AB.WERT", "bleibt nicht", audit: false)
        brain.set("^TEST.ABC.WERT", "bleibt", audit: false)

        brain.killTree(prefix: "^TEST.AB", audit: false)

        XCTAssertNil(brain.get("^TEST.AB.WERT") as String?)
        XCTAssertEqual(brain.get("^TEST.ABC.WERT"), "bleibt")
    }

    /// SICHERUNG: ein Prefix, das nach dem Abschneiden nur noch "^" ist,
    /// darf NICHT den ganzen Kernel leeren.
    func testKillTreeVerweigertAllesLoeschen() {
        brain.set("^TEST.SICHER.WERT", "muss bleiben", audit: false)

        brain.killTree(prefix: "^", audit: false)
        XCTAssertEqual(brain.get("^TEST.SICHER.WERT"), "muss bleiben",
                       "killTree('^') haette den gesamten Kernel geleert")

        brain.killTree(prefix: "^.", audit: false)
        XCTAssertEqual(brain.get("^TEST.SICHER.WERT"), "muss bleiben",
                       "killTree('^.') haette den gesamten Kernel geleert")
    }
}
