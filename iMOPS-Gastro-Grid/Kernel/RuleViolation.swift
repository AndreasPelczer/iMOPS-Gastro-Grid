//
//  RuleViolation.swift
//  iMOPS-Gastro-Grid
//
//  Phase 2: Regel-IDs als First-Class Bürger mit HACCPRule-Konstanten.
//  Validierungsfunktionen liefern Result<Void, RuleViolation> statt Bool.
//  Kein "silent fail" ohne AuditEvent.
//

import Foundation

// MARK: - RuleViolation

/// A structured validation failure with a traceable rule ID.
/// Phase 3: Carries sopId + sopVersion for direct SOP traceability.
struct RuleViolation: Error {
    let ruleId: String              // z.B. "HACCP-R01", "HACCP-CCP-02"
    let reason: String              // Human-readable, max 120 chars
    let fields: [String]?           // Betroffene Felder (optional)
    let sopId: String?              // Zugehörige SOP (auto-resolved via SOPMapping)
    let sopVersion: String?         // Version der zugehörigen SOP

    init(ruleId: String, reason: String, fields: [String]? = nil, sopId: String? = nil, sopVersion: String? = nil) {
        self.ruleId = ruleId
        self.reason = String(reason.prefix(120))
        self.fields = fields
        self.sopId = sopId
        self.sopVersion = sopVersion
    }
}

// MARK: - Validation Result Typealias

typealias ValidationResult = Result<Void, RuleViolation>

// MARK: - Validatable Protocol

/// Types that can validate themselves against HACCP rules.
protocol Validatable {
    func validate() -> ValidationResult
}

// MARK: - HACCPRule Constants

/// Predefined HACCP rule IDs for consistent referencing across the system.
enum HACCPRule {
    // CCP (Critical Control Points)
    static let tempColdStorage = "HACCP-CCP-01"     // Kühlraumtemperatur max 7°C
    static let tempHotHolding = "HACCP-CCP-02"      // Warmhaltetemperatur min 65°C
    static let tempCooking = "HACCP-CCP-03"         // Kerntemperatur Garen min 72°C

    // PRP (Prerequisite Programs)
    static let cleaningInterval = "HACCP-PRP-01"    // Reinigungsintervall
    static let supplierCheck = "HACCP-PRP-02"       // Lieferantenkontrolle

    // General Rules
    static let pathInvalid = "HACCP-R01"            // Ungültiger Kernel-Pfad
    static let taskInvalid = "HACCP-R02"            // Task-Daten ungültig
    static let weightInvalid = "HACCP-R03"          // Gewichtung außerhalb 1-100
    static let archiveInvalid = "HACCP-R04"         // Archivierung nicht möglich
    static let dayNotClosed = "HACCP-R05"           // Tag nicht abgeschlossen
    static let taskIncomplete = "HACCP-R06"         // Task unvollständig
}

// MARK: - KernelValidator

/// Validates kernel operations before execution.
/// Returns RuleViolation with ruleId + reason instead of silent failure.
@available(iOS 17.0, *)
struct KernelValidator {

    // MARK: - Path Validation

    /// Validate a kernel path. Returns RuleViolation if invalid.
    static func validatePath(_ path: String) -> ValidationResult {
        guard !path.isEmpty else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.pathInvalid,
                reason: "Leerer Pfad ist nicht erlaubt",
                fields: ["path"]
            ))
        }

        guard path.hasPrefix("^") else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.pathInvalid,
                reason: "Pfad muss mit ^ beginnen: \(String(path.prefix(20)))",
                fields: ["path"]
            ))
        }

        guard !path.contains(" ") else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.pathInvalid,
                reason: "Pfad darf keine Leerzeichen enthalten",
                fields: ["path"]
            ))
        }

        return .success(())
    }

    // MARK: - Task Validation

    /// Validate a task before creation.
    static func validateTaskCreation(id: String, title: String, weight: Int) -> ValidationResult {
        guard !id.isEmpty else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.taskInvalid,
                reason: "Task-ID darf nicht leer sein",
                fields: ["id"]
            ))
        }

        guard !title.isEmpty else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.taskInvalid,
                reason: "Task-Titel darf nicht leer sein",
                fields: ["title"]
            ))
        }

        guard weight > 0 && weight <= 100 else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.weightInvalid,
                reason: "Gewichtung muss zwischen 1 und 100 liegen: \(weight)",
                fields: ["weight"]
            ))
        }

        return .success(())
    }

    // MARK: - Temperature Validation (CCP)

    /// Validate cold storage temperature (max allowed, default 7°C).
    static func validateColdStorage(_ temperature: Double, maxAllowed: Double = 7.0) -> ValidationResult {
        guard temperature <= maxAllowed else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.tempColdStorage,
                reason: "Kühlraumtemperatur \(String(format: "%.1f", temperature))°C über Grenzwert \(String(format: "%.1f", maxAllowed))°C",
                fields: ["temperature"]
            ))
        }
        return .success(())
    }

    /// Validate hot holding temperature (min required, default 65°C).
    static func validateHotHolding(_ temperature: Double, minRequired: Double = 65.0) -> ValidationResult {
        guard temperature >= minRequired else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.tempHotHolding,
                reason: "Warmhaltetemperatur \(String(format: "%.1f", temperature))°C unter Mindestgrenze \(String(format: "%.1f", minRequired))°C",
                fields: ["temperature"]
            ))
        }
        return .success(())
    }

    /// Validate core temperature for cooking (min required, default 72°C).
    static func validateCoreTemperature(_ temperature: Double, minRequired: Double = 72.0) -> ValidationResult {
        guard temperature >= minRequired else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.tempCooking,
                reason: "Kerntemperatur \(String(format: "%.1f", temperature))°C unter Mindestgrenze \(String(format: "%.1f", minRequired))°C",
                fields: ["coreTemperature"]
            ))
        }
        return .success(())
    }

    /// Generic temperature validation (backwards compatible).
    static func validateTemperature(_ temperature: Double, maxAllowed: Double = 7.0, context: String = "Kühllagerung") -> ValidationResult {
        guard temperature <= maxAllowed else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.tempColdStorage,
                reason: "\(context): Temperatur \(String(format: "%.1f", temperature))°C über Grenzwert \(String(format: "%.1f", maxAllowed))°C",
                fields: ["temperature"]
            ))
        }
        return .success(())
    }

    // MARK: - Archive Validation

    /// Validate that a task can be completed (all required fields present).
    static func validateTaskCompletion(id: String) -> ValidationResult {
        let title: String? = iMOPS.GET(.task(id, "TITLE"))
        guard title != nil && !(title?.isEmpty ?? true) else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.archiveInvalid,
                reason: "Task \(id) hat keinen Titel — Archivierung nicht möglich",
                fields: ["title"]
            ))
        }

        let status: String? = iMOPS.GET(.task(id, "STATUS"))
        guard status == "OPEN" else {
            return .failure(RuleViolation(
                ruleId: HACCPRule.archiveInvalid,
                reason: "Task \(id) ist nicht offen (Status: \(status ?? "nil"))",
                fields: ["status"]
            ))
        }

        return .success(())
    }

    // MARK: - Rule ID Format Validation

    /// Checks that a ruleId matches the expected format (HACCP-Rxx, HACCP-CCP-xx, or HACCP-PRP-xx).
    static func isValidRuleIdFormat(_ ruleId: String) -> Bool {
        let pattern = #"^HACCP-(R\d{2}|CCP-\d{2}|PRP-\d{2})$"#
        return ruleId.range(of: pattern, options: .regularExpression) != nil
    }
}

// MARK: - TaskValidator (HACCP-specific)

/// Validates task-level operations against HACCP rules.
/// Combines multiple checks for a single task save operation.
@available(iOS 17.0, *)
struct TaskValidator {

    /// Validate a task save operation including temperature checks.
    static func validateSave(
        taskType: String?,
        temperature: Double? = nil,
        coreTemperature: Double? = nil
    ) -> ValidationResult {
        // Cold storage check
        if let temp = temperature, taskType == "COLD_STORAGE" {
            switch KernelValidator.validateColdStorage(temp) {
            case .failure(let v): return .failure(v)
            case .success: break
            }
        }

        // Hot holding check
        if let temp = temperature, taskType == "HOT_HOLDING" {
            switch KernelValidator.validateHotHolding(temp) {
            case .failure(let v): return .failure(v)
            case .success: break
            }
        }

        // Core temperature (cooking) check
        if let coreTemp = coreTemperature, taskType == "COOKING" {
            switch KernelValidator.validateCoreTemperature(coreTemp) {
            case .failure(let v): return .failure(v)
            case .success: break
            }
        }

        return .success(())
    }
}
