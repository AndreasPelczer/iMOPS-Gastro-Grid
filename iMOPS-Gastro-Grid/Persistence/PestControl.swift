//
//  PestControl.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4 A.2: Schädlingsbekämpfung
//  PestControlStation + PestControlCheck Models.
//  Köderstationen mit Kontrollintervall, Eskalation bei Befund.
//

import Foundation
import SwiftData

// MARK: - PestControlStation

@available(iOS 17.0, *)
@Model
class PestControlStation {
    var id: UUID
    var stationNumber: String      // "K01", "K02" etc.
    var location: String           // "Küche Eingang", "Lager Ecke NW"
    var type: String               // "Köderbox", "Falle", "UV-Lampe"
    var installDate: Date
    var lastChecked: Date?
    var checkInterval: Int         // Tage zwischen Kontrollen
    var isActive: Bool
    var notes: String?

    init(stationNumber: String, location: String, type: String, checkInterval: Int = 30) {
        self.id = UUID()
        self.stationNumber = stationNumber
        self.location = location
        self.type = type
        self.installDate = Date()
        self.checkInterval = checkInterval
        self.isActive = true
    }

    var isDue: Bool {
        guard let last = lastChecked else { return true }
        return Date().timeIntervalSince(last) > Double(checkInterval * 86400)
    }
}

// MARK: - PestControlCheck

@available(iOS 17.0, *)
@Model
class PestControlCheck {
    var id: UUID
    var stationId: UUID
    var checkDate: Date
    var checkedBy: String
    var findings: String           // "Keine", "Köder angenommen", "Befall"
    var action: String?            // Maßnahme bei Fund
    var reported: Bool             // An Schädlingsbekämpfer gemeldet?
    var notes: String?

    init(stationId: UUID, checkedBy: String, findings: String = "Keine") {
        self.id = UUID()
        self.stationId = stationId
        self.checkDate = Date()
        self.checkedBy = checkedBy
        self.findings = findings
        self.reported = false
    }

    var hasFindings: Bool {
        findings != "Keine"
    }
}
