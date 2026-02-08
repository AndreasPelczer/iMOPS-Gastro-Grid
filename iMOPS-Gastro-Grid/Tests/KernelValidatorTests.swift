//
//  KernelValidatorTests.swift
//  iMOPS-Gastro-Grid Tests
//
//  Phase 5: Tests für KernelValidator & RuleViolation
//  Testet: Pfad-Validierung, Task-Validierung, Temperatur-CCPs, RuleId-Format
//

import XCTest
@testable import iMOPS_Gastro_Grid

@available(iOS 17.0, *)
final class KernelValidatorTests: XCTestCase {

    // MARK: - RuleViolation

    func testRuleViolationInit() {
        let violation = RuleViolation(
            ruleId: "HACCP-R01",
            reason: "Testgrund",
            fields: ["field1"]
        )
        XCTAssertEqual(violation.ruleId, "HACCP-R01")
        XCTAssertEqual(violation.reason, "Testgrund")
        XCTAssertEqual(violation.fields, ["field1"])
    }

    func testRuleViolationReasonTruncation() {
        let longReason = String(repeating: "X", count: 200)
        let violation = RuleViolation(ruleId: "HACCP-R01", reason: longReason)
        XCTAssertEqual(violation.reason.count, 120)
    }

    func testRuleViolationFieldsOptional() {
        let violation = RuleViolation(ruleId: "HACCP-R01", reason: "Test")
        XCTAssertNil(violation.fields)
    }

    func testRuleViolationIsError() {
        let violation = RuleViolation(ruleId: "HACCP-R01", reason: "Test")
        // RuleViolation conforms to Error
        let error: Error = violation
        XCTAssertNotNil(error)
    }

    // MARK: - Path Validation

    func testValidPathAccepted() {
        let result = KernelValidator.validatePath("^VALID.PATH")
        switch result {
        case .success: break
        case .failure(let v): XCTFail("Valid path rejected: \(v.reason)")
        }
    }

    func testValidPathDeep() {
        let result = KernelValidator.validatePath("^LIEFERANT.ABC123.BEWERTUNG.2026-02-08.QUALITAET")
        switch result {
        case .success: break
        case .failure(let v): XCTFail("Deep path rejected: \(v.reason)")
        }
    }

    func testEmptyPathRejected() {
        let result = KernelValidator.validatePath("")
        switch result {
        case .success: XCTFail("Empty path should be rejected")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-R01")
            XCTAssertTrue(v.fields?.contains("path") ?? false)
        }
    }

    func testPathWithoutCaretRejected() {
        let result = KernelValidator.validatePath("NO.CARET")
        switch result {
        case .success: XCTFail("Path without ^ should be rejected")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-R01")
        }
    }

    func testPathWithSpacesRejected() {
        let result = KernelValidator.validatePath("^INVALID PATH")
        switch result {
        case .success: XCTFail("Path with spaces should be rejected")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-R01")
        }
    }

    func testPathJustCaret() {
        let result = KernelValidator.validatePath("^")
        switch result {
        case .success: break // Valid: has ^, no spaces, not empty
        case .failure: break // Also acceptable — implementation may reject
        }
    }

    // MARK: - Task Validation

    func testValidTaskCreation() {
        let result = KernelValidator.validateTaskCreation(id: "001", title: "Matjes wässern", weight: 10)
        switch result {
        case .success: break
        case .failure(let v): XCTFail("Valid task rejected: \(v.reason)")
        }
    }

    func testTaskCreationEmptyId() {
        let result = KernelValidator.validateTaskCreation(id: "", title: "Test", weight: 10)
        switch result {
        case .success: XCTFail("Empty ID should be rejected")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-R02")
        }
    }

    func testTaskCreationEmptyTitle() {
        let result = KernelValidator.validateTaskCreation(id: "001", title: "", weight: 10)
        switch result {
        case .success: XCTFail("Empty title should be rejected")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-R02")
        }
    }

    func testTaskCreationWeightZero() {
        let result = KernelValidator.validateTaskCreation(id: "001", title: "Test", weight: 0)
        switch result {
        case .success: XCTFail("Weight 0 should be rejected")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-R03")
        }
    }

    func testTaskCreationWeightOver100() {
        let result = KernelValidator.validateTaskCreation(id: "001", title: "Test", weight: 101)
        switch result {
        case .success: XCTFail("Weight 101 should be rejected")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-R03")
        }
    }

    func testTaskCreationWeightBoundary() {
        // weight = 1 (minimum valid)
        let low = KernelValidator.validateTaskCreation(id: "001", title: "Test", weight: 1)
        switch low {
        case .success: break
        case .failure(let v): XCTFail("Weight 1 should be valid: \(v.reason)")
        }

        // weight = 100 (maximum valid)
        let high = KernelValidator.validateTaskCreation(id: "001", title: "Test", weight: 100)
        switch high {
        case .success: break
        case .failure(let v): XCTFail("Weight 100 should be valid: \(v.reason)")
        }
    }

    // MARK: - Temperature Validation (CCP-02: Kühlung)

    func testCoolingTempOk() {
        let result = KernelValidator.validateTemperature(4.5, maxAllowed: 7.0, context: "Kühlraum 1")
        switch result {
        case .success: break
        case .failure(let v): XCTFail("4.5°C should be OK: \(v.reason)")
        }
    }

    func testCoolingTempExact() {
        // Genau 7.0°C = Grenzwert = OK
        let result = KernelValidator.validateTemperature(7.0, maxAllowed: 7.0)
        switch result {
        case .success: break
        case .failure(let v): XCTFail("7.0°C should be OK at boundary: \(v.reason)")
        }
    }

    func testCoolingTempFail() {
        let result = KernelValidator.validateTemperature(9.5, maxAllowed: 7.0, context: "Kühlraum 2")
        switch result {
        case .success: XCTFail("9.5°C should fail CCP-02")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-CCP-02")
            XCTAssertTrue(v.reason.contains("9.5"))
            XCTAssertTrue(v.reason.contains("Kühlraum 2"))
        }
    }

    func testCoolingTempNegative() {
        // -18°C (Tiefkühlung) gegen 7°C Grenzwert = OK
        let result = KernelValidator.validateTemperature(-18.0, maxAllowed: 7.0)
        switch result {
        case .success: break
        case .failure(let v): XCTFail("-18°C should be OK: \(v.reason)")
        }
    }

    // MARK: - Core Temperature Validation (CCP-01: Kerntemperatur)

    func testCoreTempOk() {
        let result = KernelValidator.validateCoreTemperature(75.0, minRequired: 72.0)
        switch result {
        case .success: break
        case .failure(let v): XCTFail("75°C core should be OK: \(v.reason)")
        }
    }

    func testCoreTempExact() {
        // Genau 72.0°C = Mindestgrenze = OK
        let result = KernelValidator.validateCoreTemperature(72.0, minRequired: 72.0)
        switch result {
        case .success: break
        case .failure(let v): XCTFail("72°C should be OK at boundary: \(v.reason)")
        }
    }

    func testCoreTempFail() {
        let result = KernelValidator.validateCoreTemperature(65.0, minRequired: 72.0)
        switch result {
        case .success: XCTFail("65°C should fail CCP-01")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-CCP-01")
            XCTAssertTrue(v.reason.contains("65.0"))
        }
    }

    func testCoreTempCustomThreshold() {
        // Geflügel: min 80°C
        let result = KernelValidator.validateCoreTemperature(75.0, minRequired: 80.0)
        switch result {
        case .success: XCTFail("75°C should fail against 80°C threshold")
        case .failure(let v):
            XCTAssertEqual(v.ruleId, "HACCP-CCP-01")
        }
    }

    // MARK: - Rule ID Format

    func testValidRuleIdFormats() {
        XCTAssertTrue(KernelValidator.isValidRuleIdFormat("HACCP-R01"))
        XCTAssertTrue(KernelValidator.isValidRuleIdFormat("HACCP-R02"))
        XCTAssertTrue(KernelValidator.isValidRuleIdFormat("HACCP-R99"))
        XCTAssertTrue(KernelValidator.isValidRuleIdFormat("HACCP-CCP-01"))
        XCTAssertTrue(KernelValidator.isValidRuleIdFormat("HACCP-CCP-02"))
    }

    func testInvalidRuleIdFormats() {
        XCTAssertFalse(KernelValidator.isValidRuleIdFormat(""))
        XCTAssertFalse(KernelValidator.isValidRuleIdFormat("HACCP"))
        XCTAssertFalse(KernelValidator.isValidRuleIdFormat("HACCP-R1"))      // Muss 2 Ziffern sein
        XCTAssertFalse(KernelValidator.isValidRuleIdFormat("HACCP-R001"))    // Max 2 Ziffern
        XCTAssertFalse(KernelValidator.isValidRuleIdFormat("haccp-R01"))     // Case-sensitiv
        XCTAssertFalse(KernelValidator.isValidRuleIdFormat("RANDOM-TEXT"))
    }
}
