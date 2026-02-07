//
//  HACCPExporter.swift
//  iMOPS-Gastro-Grid
//
//  Source: iMOPS-Haccp (einziges Vorkommen)
//
//  HACCP-konforme Berichtsgenerierung und Export.
//  Unterstützt: Text, CSV, JSON für Compliance-Dokumentation.
//
//  Berichtstypen:
//  - Tagesbericht: Alle Aktionen eines Tages
//  - Audit-Export: Für externe Prüfer (TÜV, DEKRA)
//  - Journal-Export: Vollständige Event-Historie
//
//  Phase 1 Audit-Ready:
//  - iMOPSVersion aus Bundle
//  - Export-Seal (SHA-256) über den Payload
//  - Standardisierter ExportHeader
//

import Foundation
import SwiftData

/// HACCP-compliant report generator and exporter.
@available(iOS 17.0, *)
struct HACCPExporter {

    // MARK: - App Version

    /// Read the iMOPS version from the app bundle.
    static var iMOPSVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"
        return "\(version) (\(build))"
    }

    /// Short version string (no build number) for footers.
    static var iMOPSVersionShort: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    // MARK: - Export Header

    /// Standardized export header for all formats.
    struct ExportHeader {
        let generatedAt: Date
        let rangeFrom: Date
        let rangeTo: Date
        let iMOPSVersion: String
        let integrityStatus: String
        let integrityCheckedAt: Date?
        let sealHash: String?
    }

    // MARK: - Metadata

    /// Standard metadata header for all exports.
    /// "Jeder Export ist sofort ablagefähig." – Prüfer-Perspektive
    private static func metadataBlock(date: Date, format: String, auditTrail: AuditTrail? = nil, sealHash: String? = nil) -> String {
        let df = DateFormatter()
        df.dateFormat = "dd.MM.yyyy"
        let tf = DateFormatter()
        tf.dateFormat = "dd.MM.yyyy HH:mm"

        var meta = ""
        meta += "Betrieb: [Betriebsname konfigurieren]\n"
        meta += "Zeitraum: \(df.string(from: date))\n"
        meta += "Exportiert am: \(tf.string(from: Date()))\n"
        meta += "Quelle: iMOPS \(iMOPSVersion) HACCP\n"
        meta += "Format: \(format)\n"
        if let trail = auditTrail {
            let valid = trail.verifyIntegrity()
            meta += "Integritätsstatus: \(valid ? "OK – keine Manipulation erkannt" : "WARNUNG – Integritätsverletzung")\n"
        }
        if let seal = sealHash {
            meta += "Seal: \(ExportSeal.shortened(seal))\n"
        }
        meta += "Vollständigkeit: Dieser Export enthält alle relevanten Daten für den angegebenen Zeitraum gemäß Systemstand.\n"
        return meta
    }

    // MARK: - Tagesbericht (Daily Report)

    /// Result of a daily report generation, including the content and its seal.
    struct DailyReportResult {
        let content: String
        let sealHash: String
    }

    /// Generate a daily HACCP report in text format with export seal.
    static func generateDailyReport(
        date: Date,
        auditTrail: AuditTrail,
        journal: Journal,
        brain: TheBrain
    ) -> DailyReportResult {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd.MM.yyyy"
        let dateString = formatter.string(from: date)

        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm:ss"

        // Build the report body first (without metadata, seal will be computed over this)
        var body = ""

        // Section 1: Audit entries for the day
        let auditEntries = auditTrail.fetchEntries(for: date)
        body += "── AKTIONEN (\(auditEntries.count)) ──────────────────────────\n\n"

        for entry in auditEntries {
            let time = timeFormatter.string(from: entry.timestamp)
            body += "[\(time)] \(entry.action)"
            if let key = entry.key { body += " \(key)" }
            if let result = entry.result { body += " [\(result)]" }
            body += " (User: \(entry.userId))"
            if let reason = entry.reason { body += " — \(reason)" }
            if let details = entry.details, entry.reason == nil { body += " – \(details)" }
            if let ruleId = entry.ruleId { body += " [Rule: \(ruleId)]" }
            if let sopId = entry.sopId {
                body += " [SOP: \(sopId)"
                if let sopVer = entry.sopVersion { body += " v\(sopVer)" }
                body += "]"
            }
            body += "\n"
        }

        // Section 2: Archive records
        body += "\n── VERSIEGELTE RECORDS ──────────────────────────\n\n"
        body += brain.exportLog()

        // Section 3: Integrity status
        let integrity = IntegrityVerifier.verify(auditTrail: auditTrail, journal: journal)
        body += "\n\n── INTEGRITÄTS-PRÜFUNG ────────────────────────\n\n"
        body += "Status: \(integrity.isValid ? "GÜLTIG" : "VERLETZUNG ERKANNT")\n"
        body += "Audit-Chain: \(integrity.auditChainValid ? "OK" : "FEHLER")\n"
        body += "Journal: \(integrity.journalConsistent ? "OK" : "FEHLER")\n"
        body += "Events gesamt: \(integrity.eventCount)\n"
        body += "Audit-Einträge gesamt: \(integrity.auditEntryCount)\n"
        if let failedId = integrity.failedEventId {
            body += "Abweichung bei Event: \(failedId.uuidString.prefix(8))…\n"
        }

        // Compute seal over the body
        let sealHash = ExportSeal.generate(from: body)

        // Assemble the full report with header
        var report = """
        ══════════════════════════════════════════════════════════
                     iMOPS HACCP TAGESBERICHT
                     Datum: \(dateString)
        ══════════════════════════════════════════════════════════

        """

        report += metadataBlock(date: date, format: "Tagesbericht (Text)", auditTrail: auditTrail, sealHash: sealHash)
        report += "\n"
        report += body

        report += "\n── ENDE DES BERICHTS ──────────────────────────\n"
        report += "Generiert: \(Date().description)\n"
        report += "System: iMOPS \(iMOPSVersion) HACCP\n"
        report += "Seal: \(ExportSeal.shortened(sealHash))\n"
        report += "Dokumentationsmodus: Vollständig – alle Aktionen journalisiert\n"

        // Log the export as AuditEvent
        auditTrail.log(
            action: "EXPORT_CREATED",
            userId: "SYSTEM",
            details: "Tagesbericht \(dateString)",
            actorType: "system",
            objectType: "Export",
            result: "OK",
            meta: "{\"format\":\"text\",\"sealHash\":\"\(sealHash)\",\"date\":\"\(dateString)\"}"
        )

        return DailyReportResult(content: report, sealHash: sealHash)
    }

    // MARK: - CSV Export

    /// Result of a CSV export, including content and seal.
    struct CSVExportResult {
        let content: String
        let sealHash: String
    }

    /// Export audit trail as CSV (semicolon-separated for German locale).
    static func exportAuditCSV(auditTrail: AuditTrail, from startDate: Date? = nil, to endDate: Date? = nil) -> CSVExportResult {
        let entries: [AuditLogEntry]
        if let start = startDate, let end = endDate {
            entries = auditTrail.fetchAllEntries().filter { entry in
                entry.timestamp >= start && entry.timestamp <= end
            }
        } else {
            entries = auditTrail.fetchAllEntries()
        }

        let isoFormatter = ISO8601DateFormatter()

        // Build data rows first for seal calculation
        var dataRows = "ID;Timestamp;Action;Result;Reason;RuleId;SOP;Key;UserID;DeviceID;Details;Hash\n"

        for entry in entries {
            let sopRef = [entry.sopId, entry.sopVersion].compactMap { $0 }.joined(separator: " v")
            let fields = [
                entry.id.uuidString,
                isoFormatter.string(from: entry.timestamp),
                entry.action,
                entry.result ?? "",
                entry.reason ?? "",
                entry.ruleId ?? "",
                sopRef,
                entry.key ?? "",
                entry.userId,
                entry.deviceId,
                entry.details ?? "",
                entry.chainHash
            ]
            dataRows += fields.joined(separator: ";") + "\n"
        }

        let sealHash = ExportSeal.generate(from: dataRows)

        // Assemble full CSV with metadata header
        var csv = "# \(metadataBlock(date: Date(), format: "Audit CSV", auditTrail: auditTrail, sealHash: sealHash).replacingOccurrences(of: "\n", with: "\n# "))\n"
        csv += dataRows

        // Log export
        auditTrail.log(
            action: "EXPORT_CREATED",
            userId: "SYSTEM",
            details: "Audit CSV (\(entries.count) Einträge)",
            actorType: "system",
            objectType: "Export",
            result: "OK",
            meta: "{\"format\":\"csv\",\"sealHash\":\"\(sealHash)\",\"entryCount\":\(entries.count)}"
        )

        return CSVExportResult(content: csv, sealHash: sealHash)
    }

    // MARK: - JSON Export

    /// Result of a JSON export, including content and seal.
    struct JSONExportResult {
        let content: String
        let sealHash: String
    }

    /// Export journal events as JSON for API integration.
    static func exportJournalJSON(journal: Journal, auditTrail: AuditTrail? = nil) -> JSONExportResult {
        let events = journal.fetchAll()
        let isoFormatter = ISO8601DateFormatter()

        var jsonEvents: [[String: Any]] = []
        for event in events {
            var dict: [String: Any] = [
                "id": event.id.uuidString,
                "timestamp": isoFormatter.string(from: event.ts),
                "type": event.eventTypeRaw,
                "path": event.path,
                "userId": event.userId,
                "deviceId": event.deviceId,
                "sequenceNumber": event.sequenceNumber
            ]
            if let value = event.value {
                dict["value"] = value
            }
            jsonEvents.append(dict)
        }

        let df = DateFormatter()
        df.dateFormat = "dd.MM.yyyy HH:mm"

        let wrapper: [String: Any] = [
            "export": "iMOPS-Journal",
            "iMOPSVersion": iMOPSVersion,
            "betrieb": "[Betriebsname konfigurieren]",
            "exportDate": isoFormatter.string(from: Date()),
            "exportDateReadable": df.string(from: Date()),
            "quelle": "iMOPS \(iMOPSVersion) HACCP",
            "eventCount": events.count,
            "events": jsonEvents
        ]

        let jsonString: String
        if let data = try? JSONSerialization.data(withJSONObject: wrapper, options: [.prettyPrinted, .sortedKeys]),
           let string = String(data: data, encoding: .utf8) {
            jsonString = string
        } else {
            jsonString = "{\"error\": \"Export failed\"}"
        }

        let sealHash = ExportSeal.generate(from: jsonString)

        // Log export
        auditTrail?.log(
            action: "EXPORT_CREATED",
            userId: "SYSTEM",
            details: "Journal JSON (\(events.count) Events)",
            actorType: "system",
            objectType: "Export",
            result: "OK",
            meta: "{\"format\":\"json\",\"sealHash\":\"\(sealHash)\",\"eventCount\":\(events.count)}"
        )

        return JSONExportResult(content: jsonString, sealHash: sealHash)
    }
}
