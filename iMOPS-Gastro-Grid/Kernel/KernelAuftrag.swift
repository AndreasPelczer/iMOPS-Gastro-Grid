//
//  KernelAuftrag.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase B: Kernel-native Job/Auftrag-Repraesentation.
//
//  Liest und schreibt Job-Daten aus/in TheBrain (^TASK.{id}.*).
//  Ersetzt @ObservedObject var job: Auftrag und @FetchRequest in Views.
//
//  Brain-Key-Schema:
//    ^TASK.{id}.TITLE           = processingDetails
//    ^TASK.{id}.STATUS          = "OPEN"/"ON_HOLD"/"DONE" (Meier-Score)
//    ^TASK.{id}.JOB_STATUS      = AuftragStatus.rawValue (UI)
//    ^TASK.{id}.WEIGHT          = Int (Meier-Score)
//    ^TASK.{id}.CREATED         = Double (timestamp)
//    ^TASK.{id}.EVENT_ID        = String (Event-Referenz)
//    ^TASK.{id}.EMPLOYEE_NAME   = String
//    ^TASK.{id}.STORAGE_LOC     = String
//    ^TASK.{id}.STORAGE_NOTE    = String
//    ^TASK.{id}.HOT_DELIVERY    = "true"/"false"
//    ^TASK.{id}.IS_COMPLETED    = "true"/"false"
//    ^TASK.{id}.TOTAL_TIME      = Double
//    ^TASK.{id}.LAST_START      = Double (timestamp)
//    ^TASK.{id}.EXTRAS          = String (JSON)
//

import Foundation
import SwiftUI

@available(iOS 17.0, *)
struct KernelAuftrag: Identifiable, Hashable {
    let id: String
    let processingDetails: String
    let employeeName: String
    let storageLocation: String
    let storageNote: String
    let deliveryTemperature: Bool
    let isCompleted: Bool
    let status: AuftragStatus
    let totalProcessingTime: TimeInterval
    let lastStartTime: Date?
    let extras: String?
    let eventID: String

    var statusColor: Color { status.color }
    var title: String { processingDetails }

    // MARK: - Load from Brain

    static func load(id: String) -> KernelAuftrag? {
        let brain = TheBrain.shared
        guard let title: String = brain.get("^TASK.\(id).TITLE") else { return nil }

        let empName: String = brain.get("^TASK.\(id).EMPLOYEE_NAME") ?? ""
        let storageLoc: String = brain.get("^TASK.\(id).STORAGE_LOC") ?? ""
        let storNote: String = brain.get("^TASK.\(id).STORAGE_NOTE") ?? ""
        let hotStr: String = brain.get("^TASK.\(id).HOT_DELIVERY") ?? "false"
        let completedStr: String = brain.get("^TASK.\(id).IS_COMPLETED") ?? "false"
        let statusStr: String = brain.get("^TASK.\(id).JOB_STATUS") ?? "pending"

        // totalProcessingTime: kann als Double oder String gespeichert sein
        var totalTime: TimeInterval = 0
        if let d: Double = brain.get("^TASK.\(id).TOTAL_TIME") {
            totalTime = d
        } else if let s: String = brain.get("^TASK.\(id).TOTAL_TIME"),
                  let d = Double(s) {
            totalTime = d
        }

        // lastStartTime
        var lastStart: Date?
        if let ts: Double = brain.get("^TASK.\(id).LAST_START") {
            lastStart = Date(timeIntervalSince1970: ts)
        } else if let tsStr: String = brain.get("^TASK.\(id).LAST_START"),
                  let ts = Double(tsStr) {
            lastStart = Date(timeIntervalSince1970: ts)
        }

        let extrasStr: String? = brain.get("^TASK.\(id).EXTRAS")
        let evtID: String = brain.get("^TASK.\(id).EVENT_ID") ?? ""

        return KernelAuftrag(
            id: id,
            processingDetails: title,
            employeeName: empName,
            storageLocation: storageLoc,
            storageNote: storNote,
            deliveryTemperature: hotStr == "true",
            isCompleted: completedStr == "true",
            status: AuftragStatus(rawValue: statusStr) ?? .pending,
            totalProcessingTime: totalTime,
            lastStartTime: lastStart,
            extras: extrasStr,
            eventID: evtID
        )
    }

    /// Alle Jobs aus dem Brain (^TASK.*).
    static func loadAll() -> [KernelAuftrag] {
        let brain = TheBrain.shared
        let ids = brain.entityIDs("^TASK")
        return ids.compactMap { load(id: $0) }
    }

    /// Jobs fuer ein bestimmtes Event.
    static func loadForEvent(eventID: String) -> [KernelAuftrag] {
        guard !eventID.isEmpty else { return [] }
        return loadAll().filter { $0.eventID == eventID }
    }

    /// Aktive (nicht erledigte) Jobs.
    static func loadActive() -> [KernelAuftrag] {
        loadAll().filter { !$0.isCompleted }
    }

    // MARK: - Create

    @discardableResult
    static func create(
        eventID: String,
        processingDetails: String,
        employeeName: String = "",
        storageLocation: String = "",
        storageNote: String = "",
        deliveryTemperature: Bool = false,
        status: AuftragStatus = .pending,
        extras: String? = nil
    ) -> KernelAuftrag {
        let brain = TheBrain.shared
        let id = UUID().uuidString

        brain.set("^TASK.\(id).TITLE", processingDetails)
        brain.set("^TASK.\(id).JOB_STATUS", status.rawValue)
        brain.set("^TASK.\(id).EVENT_ID", eventID)
        brain.set("^TASK.\(id).EMPLOYEE_NAME", employeeName)
        brain.set("^TASK.\(id).STORAGE_LOC", storageLocation)
        brain.set("^TASK.\(id).STORAGE_NOTE", storageNote)
        brain.set("^TASK.\(id).HOT_DELIVERY", deliveryTemperature ? "true" : "false")
        brain.set("^TASK.\(id).IS_COMPLETED", status == .completed ? "true" : "false")
        brain.set("^TASK.\(id).TOTAL_TIME", 0.0)
        brain.set("^TASK.\(id).CREATED", Date().timeIntervalSince1970)

        // Meier-Score Status
        let meierStatus = status == .onHold ? "ON_HOLD" : (status == .completed ? "DONE" : "OPEN")
        brain.set("^TASK.\(id).STATUS", meierStatus)

        // Weight fuer Meier-Score
        let payload = AuftragExtrasPayload.from(extras)
        let weight = 10 + (payload.lineItems.count * 5)
        brain.set("^TASK.\(id).WEIGHT", weight)

        if let e = extras {
            brain.set("^TASK.\(id).EXTRAS", e)
        }

        return KernelAuftrag(
            id: id,
            processingDetails: processingDetails,
            employeeName: employeeName,
            storageLocation: storageLocation,
            storageNote: storageNote,
            deliveryTemperature: deliveryTemperature,
            isCompleted: status == .completed,
            status: status,
            totalProcessingTime: 0,
            lastStartTime: nil,
            extras: extras,
            eventID: eventID
        )
    }

    // MARK: - Update

    static func update(
        id: String,
        processingDetails: String? = nil,
        employeeName: String? = nil,
        storageLocation: String? = nil,
        storageNote: String? = nil,
        deliveryTemperature: Bool? = nil,
        extras: String? = nil
    ) {
        let brain = TheBrain.shared
        if let v = processingDetails { brain.set("^TASK.\(id).TITLE", v) }
        if let v = employeeName { brain.set("^TASK.\(id).EMPLOYEE_NAME", v) }
        if let v = storageLocation { brain.set("^TASK.\(id).STORAGE_LOC", v) }
        if let v = storageNote { brain.set("^TASK.\(id).STORAGE_NOTE", v) }
        if let v = deliveryTemperature { brain.set("^TASK.\(id).HOT_DELIVERY", v ? "true" : "false") }
        if let v = extras { brain.set("^TASK.\(id).EXTRAS", v) }
    }

    // MARK: - Status

    static func setStatus(id: String, _ newStatus: AuftragStatus) {
        let brain = TheBrain.shared

        // Timer akkumulieren wenn Job vorher lief
        let oldStatus: String = brain.get("^TASK.\(id).JOB_STATUS") ?? "pending"
        if oldStatus == AuftragStatus.inProgress.rawValue {
            if let lastTs: Double = brain.get("^TASK.\(id).LAST_START") {
                let elapsed = Date().timeIntervalSince1970 - lastTs
                let total: Double = brain.get("^TASK.\(id).TOTAL_TIME") ?? 0.0
                brain.set("^TASK.\(id).TOTAL_TIME", total + elapsed)
            }
        }

        // Neuen Status setzen
        brain.set("^TASK.\(id).JOB_STATUS", newStatus.rawValue)
        brain.set("^TASK.\(id).IS_COMPLETED", newStatus == .completed ? "true" : "false")

        // Meier-Score Status Mapping
        switch newStatus {
        case .pending, .inProgress:
            brain.set("^TASK.\(id).STATUS", "OPEN")
        case .onHold:
            brain.set("^TASK.\(id).STATUS", "ON_HOLD")
        case .completed:
            brain.set("^TASK.\(id).STATUS", "DONE")
        }

        // Timer-Kontrolle
        if newStatus == .inProgress {
            brain.set("^TASK.\(id).LAST_START", Date().timeIntervalSince1970)
        } else {
            brain.kill("^TASK.\(id).LAST_START")
        }
    }

    // MARK: - Delete

    static func delete(id: String) {
        TheBrain.shared.killTree(prefix: "^TASK.\(id)")
    }

    // MARK: - Extras

    var extrasPayload: AuftragExtrasPayload {
        AuftragExtrasPayload.from(extras)
    }

    static func saveExtras(id: String, _ payload: AuftragExtrasPayload) {
        if let json = payload.toJSONString() {
            TheBrain.shared.set("^TASK.\(id).EXTRAS", json)
        }
    }

    // MARK: - ChefIQ PINS

    static func syncChefIQPins(id: String, allergens: [String], nutrition: NutritionSnapshot?) {
        var medicalString = "ALLERGENE: \(allergens.joined(separator: ","))"
        if let n = nutrition {
            medicalString += " | BE: \(n.beValue) | kcal: \(n.calories)"
        }
        TheBrain.shared.set("^TASK.\(id).PINS.MEDICAL", medicalString)
    }

    // MARK: - Display Helpers

    var displayTitle: String {
        if !processingDetails.isEmpty { return processingDetails }
        if !employeeName.isEmpty { return "Auftrag fuer \(employeeName)" }
        return "Auftrag"
    }

    func calculateCurrentTotalTime(currentDate: Date = Date()) -> TimeInterval {
        var total = totalProcessingTime
        if status == .inProgress, let start = lastStartTime {
            total += currentDate.timeIntervalSince(start)
        }
        return total
    }

    func formattedTime(totalSeconds: TimeInterval) -> String {
        let seconds = Int(totalSeconds)
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%02d:%02d:%02d", h, m, s)
    }
}
