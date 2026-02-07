//
//  CleaningRecord.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4 A.1: Reinigung & Desinfektion
//  CleaningRecord + CleaningSchedule Models.
//  Jede Reinigung wird protokolliert, Gegenkontrolle (4-Augen-Prinzip).
//

import Foundation
import SwiftData

// MARK: - CleaningRecord

@available(iOS 17.0, *)
@Model
class CleaningRecord {
    var id: UUID
    var area: String               // "Küche", "Kühlraum", "Lager"
    var date: Date
    var performedBy: String        // User-ID
    var method: String?            // "Wischen", "Desinfektion", "Grundreinigung"
    var chemicals: String?         // Verwendete Mittel
    var verified: Bool             // Gegenkontrolle erfolgt?
    var verifiedBy: String?        // Wer hat geprüft?
    var verifiedAt: Date?
    var sopReference: String?      // z.B. "SOP-CLEAN-01"
    var notes: String?

    init(area: String, performedBy: String, method: String? = nil, chemicals: String? = nil, sopReference: String? = nil) {
        self.id = UUID()
        self.date = Date()
        self.area = area
        self.performedBy = performedBy
        self.method = method
        self.chemicals = chemicals
        self.verified = false
        self.sopReference = sopReference
    }
}

// MARK: - CleaningSchedule

@available(iOS 17.0, *)
@Model
class CleaningSchedule {
    var id: UUID
    var area: String
    var frequency: String          // "daily", "weekly", "monthly"
    var dayOfWeek: Int?            // 1=Mo..7=So für weekly
    var dayOfMonth: Int?           // 1-31 für monthly
    var assignedTo: String?        // Verantwortlicher
    var sopReference: String?
    var isActive: Bool

    init(area: String, frequency: String, assignedTo: String? = nil, sopReference: String? = nil) {
        self.id = UUID()
        self.area = area
        self.frequency = frequency
        self.assignedTo = assignedTo
        self.sopReference = sopReference
        self.isActive = true
    }

    /// Berechnet den nächsten fälligen Termin basierend auf Frequenz.
    var nextDue: Date {
        let cal = Calendar.current
        let now = Date()
        switch frequency {
        case "daily":
            return cal.startOfDay(for: now)
        case "weekly":
            let weekday = dayOfWeek ?? 1
            var components = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)
            components.weekday = weekday
            if let candidate = cal.date(from: components), candidate >= now {
                return candidate
            }
            return cal.date(byAdding: .weekOfYear, value: 1, to: cal.date(from: components) ?? now) ?? now
        case "monthly":
            let day = dayOfMonth ?? 1
            var components = cal.dateComponents([.year, .month], from: now)
            components.day = day
            if let candidate = cal.date(from: components), candidate >= now {
                return candidate
            }
            return cal.date(byAdding: .month, value: 1, to: cal.date(from: components) ?? now) ?? now
        default:
            return now
        }
    }

    /// Ist heute fällig?
    var isDueToday: Bool {
        Calendar.current.isDateInToday(nextDue)
    }
}
