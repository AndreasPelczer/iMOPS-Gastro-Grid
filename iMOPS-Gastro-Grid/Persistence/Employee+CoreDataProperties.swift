// Source: test25B (einziges Vorkommen)

import Foundation
import CoreData

@objc(Employee)
public class Employee: NSManagedObject {}

extension Employee {
    @nonobjc public class func fetchRequest() -> NSFetchRequest<Employee> {
        return NSFetchRequest<Employee>(entityName: "Employee")
    }

    @NSManaged public var id: UUID?
    @NSManaged public var name: String?
    @NSManaged public var rolle: String?
    @NSManaged public var telefon: String?
    @NSManaged public var notiz: String?
    @NSManaged public var isActive: Bool
    @NSManaged public var pinHash: String?      // Phase 7.0: SHA256-gehashte 4-stellige PIN
    @NSManaged public var zuordnungen: NSSet?   // Phase 7: Zuordnung-Relationship
}

// MARK: - Phase 7.0 Convenience

extension Employee {
    /// Rolle als Phase 7 Enum
    var phase7Rolle: Rolle {
        Rolle(string: rolle ?? "") ?? .mitarbeiter
    }

    /// Hat der Mitarbeiter eine PIN gesetzt?
    var hatPIN: Bool {
        pinHash != nil && !(pinHash?.isEmpty ?? true)
    }

    /// Setzt eine neue PIN (wird gehashed gespeichert)
    func setPIN(_ pin: String) {
        pinHash = EmployeeAuthentication.hashPIN(pin)
    }

    /// Prueft die eingegebene PIN gegen den gespeicherten Hash
    func verifyPIN(_ pin: String) -> Bool {
        guard let stored = pinHash, !stored.isEmpty else { return false }
        return EmployeeAuthentication.hashPIN(pin) == stored
    }

    /// Sync Employee-Daten in TheBrain
    func syncToTheBrain() {
        guard let uid = id?.uuidString else { return }
        let brain = TheBrain.shared
        brain.set("^USER.\(uid).name", name ?? "")
        brain.set("^USER.\(uid).rolle", String(phase7Rolle.rawValue))
        brain.set("^USER.\(uid).aktiv", isActive ? "true" : "false")
    }
}

extension Employee: Identifiable {}
