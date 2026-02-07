//
//  Supplier.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4 A.3: Lieferantenbewertung
//  Supplier + SupplierEvaluation Models.
//  4 Bewertungskriterien, Rating A/B/C/D, Zertifikats-Ablauf-Warnung.
//

import Foundation
import SwiftData

// MARK: - Supplier

@available(iOS 17.0, *)
@Model
class Supplier {
    var id: UUID
    var name: String
    var category: String           // "Fleisch", "Gemüse", "Molkerei"
    var contactPerson: String?
    var phone: String?
    var email: String?
    var address: String?
    var certificateType: String?   // "Bio", "IFS", "FSSC"
    var certificateValidUntil: Date?
    var isActive: Bool
    var notes: String?

    init(name: String, category: String) {
        self.id = UUID()
        self.name = name
        self.category = category
        self.isActive = true
    }

    var isCertificateExpired: Bool {
        guard let valid = certificateValidUntil else { return false }
        return valid < Date()
    }

    var isCertificateExpiringSoon: Bool {
        guard let valid = certificateValidUntil else { return false }
        let thirtyDays = Date().addingTimeInterval(30 * 86400)
        return valid < thirtyDays && valid >= Date()
    }
}

// MARK: - SupplierEvaluation

@available(iOS 17.0, *)
@Model
class SupplierEvaluation {
    var id: UUID
    var supplierId: UUID
    var evaluationDate: Date
    var evaluatedBy: String

    // Bewertungskriterien (0-100)
    var qualityScore: Double       // Produktqualität
    var deliveryScore: Double      // Liefertreue
    var documentationScore: Double // Dokumentation/Zertifikate
    var complianceScore: Double    // Reklamationen/Mängel

    var nextEvaluationDue: Date
    var notes: String?

    init(supplierId: UUID, evaluatedBy: String,
         qualityScore: Double, deliveryScore: Double,
         documentationScore: Double, complianceScore: Double) {
        self.id = UUID()
        self.supplierId = supplierId
        self.evaluationDate = Date()
        self.evaluatedBy = evaluatedBy
        self.qualityScore = qualityScore
        self.deliveryScore = deliveryScore
        self.documentationScore = documentationScore
        self.complianceScore = complianceScore
        self.nextEvaluationDue = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
    }

    var overallScore: Double {
        (qualityScore + deliveryScore + documentationScore + complianceScore) / 4.0
    }

    var rating: String {
        switch overallScore {
        case 90...100: return "A"
        case 75..<90:  return "B"
        case 60..<75:  return "C"
        default:       return "D"
        }
    }
}
