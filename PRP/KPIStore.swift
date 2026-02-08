//
//  KPIStore.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: KPI-Dashboard (C.1)
//  Alles durch TheBrain — kein SwiftData.
//
//  Key-Schema:
//  ^KPI.{YYYY-MM}.{TYP}.WERT
//  ^KPI.{YYYY-MM}.{TYP}.ZIEL
//  ^KPI.{YYYY-MM}.{TYP}.NOTIZEN
//
//  TYP = reklamation | schulung | audit | abweichung | lieferant | rueckruf
//

import Foundation
import Observation

// MARK: - KPI Type Enum

enum IFSMetricType: String, CaseIterable {
    case complaints = "reklamation"
    case training = "schulung"
    case auditScore = "audit"
    case deviations = "abweichung"
    case supplierRating = "lieferant"
    case recallTime = "rueckruf"

    var displayName: String {
        switch self {
        case .complaints: return "Reklamationsquote"
        case .training: return "Schulungsquote"
        case .auditScore: return "Audit-Score"
        case .deviations: return "Abweichungsquote"
        case .supplierRating: return "Lieferanten-Rating"
        case .recallTime: return "Rückruf-Zeit"
        }
    }

    var unit: String {
        switch self {
        case .complaints: return "pro 1000"
        case .training: return "%"
        case .auditScore: return "%"
        case .deviations: return "pro Monat"
        case .supplierRating: return "Score"
        case .recallTime: return "min"
        }
    }

    var icon: String {
        switch self {
        case .complaints: return "exclamationmark.bubble"
        case .training: return "graduationcap"
        case .auditScore: return "checkmark.shield"
        case .deviations: return "arrow.triangle.2.circlepath"
        case .supplierRating: return "truck.box"
        case .recallTime: return "clock.arrow.circlepath"
        }
    }

    /// Ist der KPI besser wenn er niedriger ist?
    var lowerIsBetter: Bool {
        switch self {
        case .complaints, .deviations, .recallTime: return true
        case .training, .auditScore, .supplierRating: return false
        }
    }
}

// MARK: - Data Struct

struct KPIData: Identifiable {
    var id: String { "\(period).\(typ)" }
    let period: String              // "2026-02"
    let typ: String
    var wert: Double
    var ziel: Double
    var notizen: String

    var isOnTarget: Bool {
        let metricType = IFSMetricType(rawValue: typ)
        if metricType?.lowerIsBetter == true {
            return wert <= ziel
        }
        return wert >= ziel
    }
}

// MARK: - Store

@available(iOS 17.0, *)
@Observable
final class KPIStore {
    private let brain = TheBrain.shared

    var metrics: [KPIData] = []

    private var currentPeriod: String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM"
        return df.string(from: Date())
    }

    // MARK: - Read

    func refresh() {
        let keys = brain.keys(prefix: "^KPI.")
            .filter { $0.hasSuffix(".WERT") }

        metrics = keys.compactMap { key -> KPIData? in
            // ^KPI.{YYYY-MM}.{TYP}.WERT
            let parts = key.components(separatedBy: ".")
            guard parts.count == 4 else { return nil }
            let period = parts[1]
            let typ = parts[2]
            let p = "^KPI.\(period).\(typ)"

            return KPIData(
                period: period,
                typ: typ,
                wert: brain.get("\(p).WERT") ?? 0,
                ziel: brain.get("\(p).ZIEL") ?? 0,
                notizen: brain.get("\(p).NOTIZEN") ?? ""
            )
        }.sorted { $0.period > $1.period }
    }

    func latestMetric(type: IFSMetricType) -> KPIData? {
        metrics.filter { $0.typ == type.rawValue }.first
    }

    func previousMetric(type: IFSMetricType) -> KPIData? {
        let forType = metrics.filter { $0.typ == type.rawValue }
        return forType.count >= 2 ? forType[1] : nil
    }

    // MARK: - Write

    func setMetric(type: IFSMetricType, wert: Double, ziel: Double, notizen: String = "") {
        let period = currentPeriod
        let p = "^KPI.\(period).\(type.rawValue)"
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).WERT", wert)
        brain.set("\(p).ZIEL", ziel)
        if !notizen.isEmpty { brain.set("\(p).NOTIZEN", notizen) }

        brain.auditTrail?.log(
            action: "KPI_AKTUALISIERT",
            key: p,
            userId: userId,
            details: "\(type.displayName): \(String(format: "%.1f", wert)) (Ziel: \(String(format: "%.1f", ziel)))",
            actorType: "user",
            objectType: "KPI",
            objectId: type.rawValue,
            result: "OK"
        )

        refresh()
    }
}
