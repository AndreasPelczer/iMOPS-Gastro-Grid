//
//  KernelEmployeeTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Paket 1 Phase A: Tests fuer KernelEmployee
//  Testet: CRUD, PIN-Verifizierung, Rollen, Aktiv/Inaktiv, Display Helpers
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
@MainActor
final class KernelEmployeeTests: XCTestCase {

    let brain = TheBrain.shared

    override func setUp() {
        super.setUp()
        brain.killTree(prefix: "^USER")
        brain.killTree(prefix: "^TASK")
    }

    override func tearDown() {
        brain.killTree(prefix: "^USER")
        brain.killTree(prefix: "^TASK")
        super.tearDown()
    }

    // MARK: - Create & Load

    func testCreateAndLoad() {
        let emp = KernelEmployee.create(name: "Max Mustermann", rolle: .mitarbeiter)

        let loaded = KernelEmployee.load(id: emp.id)
        XCTAssertNotNil(loaded)
        XCTAssertEqual(loaded?.name, "Max Mustermann")
        XCTAssertEqual(loaded?.rolle, .mitarbeiter)
        XCTAssertTrue(loaded?.aktiv ?? false)
    }

    func testCreateWithAllFields() {
        let emp = KernelEmployee.create(
            name: "Anna Koch",
            rolle: .schichtleiter,
            telefon: "+49 123 456",
            notiz: "Allergikerin",
            pin: "1234"
        )

        let loaded = KernelEmployee.load(id: emp.id)!
        XCTAssertEqual(loaded.name, "Anna Koch")
        XCTAssertEqual(loaded.rolle, .schichtleiter)
        XCTAssertEqual(loaded.telefon, "+49 123 456")
        XCTAssertEqual(loaded.notiz, "Allergikerin")
        XCTAssertTrue(loaded.hatPIN)
    }

    func testCreateDefaultValues() {
        let emp = KernelEmployee.create(name: "Test")
        XCTAssertEqual(emp.rolle, .mitarbeiter)
        XCTAssertTrue(emp.aktiv)
        XCTAssertEqual(emp.telefon, "")
        XCTAssertEqual(emp.notiz, "")
    }

    func testLoadNonExistent() {
        let loaded = KernelEmployee.load(id: "NICHT_DA")
        XCTAssertNil(loaded)
    }

    // MARK: - LoadAll / LoadActive / LoadInactive

    func testLoadAll() {
        KernelEmployee.create(name: "A")
        KernelEmployee.create(name: "B")
        KernelEmployee.create(name: "C")

        let all = KernelEmployee.loadAll()
        XCTAssertEqual(all.count, 3)
    }

    func testLoadAllSortedByName() {
        KernelEmployee.create(name: "Zoe")
        KernelEmployee.create(name: "Anna")
        KernelEmployee.create(name: "Max")

        let all = KernelEmployee.loadAll()
        XCTAssertEqual(all[0].name, "Anna")
        XCTAssertEqual(all[1].name, "Max")
        XCTAssertEqual(all[2].name, "Zoe")
    }

    func testLoadActive() {
        let a = KernelEmployee.create(name: "Aktiv")
        let b = KernelEmployee.create(name: "Inaktiv")
        KernelEmployee.setActive(id: b.id, active: false)

        let active = KernelEmployee.loadActive()
        XCTAssertEqual(active.count, 1)
        XCTAssertEqual(active[0].id, a.id)
    }

    func testLoadInactive() {
        KernelEmployee.create(name: "Aktiv")
        let b = KernelEmployee.create(name: "Inaktiv")
        KernelEmployee.setActive(id: b.id, active: false)

        let inactive = KernelEmployee.loadInactive()
        XCTAssertEqual(inactive.count, 1)
        XCTAssertEqual(inactive[0].id, b.id)
    }

    // MARK: - Update

    func testUpdateName() {
        let emp = KernelEmployee.create(name: "Alt")

        KernelEmployee.update(id: emp.id, name: "Neu")

        let loaded = KernelEmployee.load(id: emp.id)
        XCTAssertEqual(loaded?.name, "Neu")
    }

    func testUpdateRolle() {
        let emp = KernelEmployee.create(name: "Test", rolle: .mitarbeiter)

        KernelEmployee.update(id: emp.id, rolle: String(Rolle.dispatcher.rawValue))

        let loaded = KernelEmployee.load(id: emp.id)
        XCTAssertEqual(loaded?.rolle, .dispatcher)
    }

    func testUpdateTelefon() {
        let emp = KernelEmployee.create(name: "Test")

        KernelEmployee.update(id: emp.id, telefon: "+49 999")

        let loaded = KernelEmployee.load(id: emp.id)
        XCTAssertEqual(loaded?.telefon, "+49 999")
    }

    func testUpdateNotiz() {
        let emp = KernelEmployee.create(name: "Test")

        KernelEmployee.update(id: emp.id, notiz: "Wichtige Info")

        let loaded = KernelEmployee.load(id: emp.id)
        XCTAssertEqual(loaded?.notiz, "Wichtige Info")
    }

    func testPartialUpdate() {
        let emp = KernelEmployee.create(name: "Max", telefon: "+49 123")

        KernelEmployee.update(id: emp.id, notiz: "Neue Notiz")

        let loaded = KernelEmployee.load(id: emp.id)
        XCTAssertEqual(loaded?.name, "Max")
        XCTAssertEqual(loaded?.telefon, "+49 123")
        XCTAssertEqual(loaded?.notiz, "Neue Notiz")
    }

    // MARK: - SetActive

    func testSetActiveToFalse() {
        let emp = KernelEmployee.create(name: "Test")
        XCTAssertTrue(emp.aktiv)

        KernelEmployee.setActive(id: emp.id, active: false)

        let loaded = KernelEmployee.load(id: emp.id)
        XCTAssertFalse(loaded?.aktiv ?? true)
    }

    func testSetActiveToTrue() {
        let emp = KernelEmployee.create(name: "Test")
        KernelEmployee.setActive(id: emp.id, active: false)
        KernelEmployee.setActive(id: emp.id, active: true)

        let loaded = KernelEmployee.load(id: emp.id)
        XCTAssertTrue(loaded?.aktiv ?? false)
    }

    // MARK: - Delete

    func testDelete() {
        let emp = KernelEmployee.create(name: "Weg")
        XCTAssertNotNil(KernelEmployee.load(id: emp.id))

        KernelEmployee.delete(id: emp.id)
        XCTAssertNil(KernelEmployee.load(id: emp.id))
    }

    func testDeleteDoesNotAffectOthers() {
        let a = KernelEmployee.create(name: "Bleibt")
        let b = KernelEmployee.create(name: "Weg")

        KernelEmployee.delete(id: b.id)

        XCTAssertNotNil(KernelEmployee.load(id: a.id))
        XCTAssertNil(KernelEmployee.load(id: b.id))
    }

    // MARK: - PIN

    func testHatPINFalseByDefault() {
        let emp = KernelEmployee.create(name: "Ohne PIN")
        XCTAssertFalse(emp.hatPIN)
    }

    func testHatPINTrueAfterSet() {
        let emp = KernelEmployee.create(name: "Test", pin: "1234")
        // Neuladen, da hatPIN aus Brain liest
        let loaded = KernelEmployee.load(id: emp.id)!
        XCTAssertTrue(loaded.hatPIN)
    }

    func testSetPINAndVerify() {
        let emp = KernelEmployee.create(name: "Test")
        emp.setPIN("5678")

        let loaded = KernelEmployee.load(id: emp.id)!
        XCTAssertTrue(loaded.verifyPIN("5678"))
    }

    func testVerifyWrongPIN() {
        let emp = KernelEmployee.create(name: "Test", pin: "1234")
        let loaded = KernelEmployee.load(id: emp.id)!
        XCTAssertFalse(loaded.verifyPIN("9999"))
    }

    func testVerifyPINWithoutPINSet() {
        let emp = KernelEmployee.create(name: "Test")
        XCTAssertFalse(emp.verifyPIN("1234"))
    }

    func testPINHashIsSHA256() {
        let hash = EmployeeAuthentication.hashPIN("1234")
        // SHA256 ergibt 64 Hex-Zeichen
        XCTAssertEqual(hash.count, 64)
    }

    func testPINHashDeterministic() {
        let h1 = EmployeeAuthentication.hashPIN("1234")
        let h2 = EmployeeAuthentication.hashPIN("1234")
        XCTAssertEqual(h1, h2)
    }

    func testPINHashDifferentForDifferentPINs() {
        let h1 = EmployeeAuthentication.hashPIN("1234")
        let h2 = EmployeeAuthentication.hashPIN("5678")
        XCTAssertNotEqual(h1, h2)
    }

    func testChangePIN() {
        let emp = KernelEmployee.create(name: "Test", pin: "1111")
        emp.setPIN("2222")

        let loaded = KernelEmployee.load(id: emp.id)!
        XCTAssertFalse(loaded.verifyPIN("1111"))
        XCTAssertTrue(loaded.verifyPIN("2222"))
    }

    func testPINIgnoredIfNotFourDigits() {
        let emp = KernelEmployee.create(name: "Test", pin: "12") // zu kurz
        let loaded = KernelEmployee.load(id: emp.id)!
        XCTAssertFalse(loaded.hatPIN)
    }

    // MARK: - Rollen

    func testAllRollen() {
        let m = KernelEmployee.create(name: "M", rolle: .mitarbeiter)
        let s = KernelEmployee.create(name: "S", rolle: .schichtleiter)
        let d = KernelEmployee.create(name: "D", rolle: .dispatcher)
        let a = KernelEmployee.create(name: "A", rolle: .admin)

        XCTAssertEqual(KernelEmployee.load(id: m.id)?.rolle, .mitarbeiter)
        XCTAssertEqual(KernelEmployee.load(id: s.id)?.rolle, .schichtleiter)
        XCTAssertEqual(KernelEmployee.load(id: d.id)?.rolle, .dispatcher)
        XCTAssertEqual(KernelEmployee.load(id: a.id)?.rolle, .admin)
    }

    // MARK: - Display Helpers

    func testInitialenZweiWorte() {
        let emp = KernelEmployee.create(name: "Max Mustermann")
        XCTAssertEqual(emp.initialen, "MM")
    }

    func testInitialenEinWort() {
        let emp = KernelEmployee.create(name: "Max")
        XCTAssertEqual(emp.initialen, "MA")
    }

    func testRolleDisplayName() {
        let emp = KernelEmployee.create(name: "Test", rolle: .dispatcher)
        XCTAssertEqual(emp.rolleDisplayName, "Dispatcher")
    }

    func testRolleColor() {
        XCTAssertEqual(KernelEmployee.create(name: "T", rolle: .mitarbeiter).rolleColor, "blue")
        XCTAssertEqual(KernelEmployee.create(name: "T", rolle: .schichtleiter).rolleColor, "orange")
        XCTAssertEqual(KernelEmployee.create(name: "T", rolle: .dispatcher).rolleColor, "purple")
        XCTAssertEqual(KernelEmployee.create(name: "T", rolle: .admin).rolleColor, "red")
    }

    // MARK: - Hashable

    func testHashableById() {
        let a = KernelEmployee(id: "SAME", name: "A", rolle: .mitarbeiter, aktiv: true, telefon: "", notiz: "")
        let b = KernelEmployee(id: "SAME", name: "B", rolle: .admin, aktiv: false, telefon: "", notiz: "")
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.hashValue, b.hashValue)
    }
}
