//
//  BackupManager.swift
//  iMOPS-Gastro-Grid
//
//  Phase C: Backup/Restore
//
//  Erstellt vollstaendige Backups (Journal + AuditTrail) als JSON
//  und stellt sie wieder her. Checksumme ueber den Payload schuetzt
//  vor Manipulation.
//
//  Backup-Format:
//  - formatVersion: 1 (fuer zukuenftige Format-Aenderungen)
//  - schemaVersion: TheBrain.schemaVersion
//  - journal: Alle Events mit Sequence-Nummern
//  - audit: Alle Eintraege mit Hash-Chain
//  - checksum: SHA-256 ueber journal+audit Content
//

import Foundation
import SwiftData
import CryptoKit
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Backup")

/// Ergebnis einer Backup-Erstellung.
struct BackupResult {
    let data: Data
    let checksum: String
    let eventCount: Int
    let auditCount: Int
    let success: Bool
    let error: String?
}

/// Ergebnis einer Backup-Validierung (ohne Import).
struct BackupValidation {
    let isValid: Bool
    let formatVersion: Int
    let schemaVersion: Int
    let iMOPSVersion: String
    let createdAt: String
    let eventCount: Int
    let auditCount: Int
    let checksumMatch: Bool
    let error: String?
}

/// Ergebnis einer Backup-Wiederherstellung.
struct RestoreResult {
    let success: Bool
    let eventsRestored: Int
    let auditEntriesRestored: Int
    let error: String?
}

@available(iOS 17.0, *)
enum BackupManager {

    /// Aktuelle Backup-Format-Version.
    static let formatVersion: Int = 1

    // MARK: - Create Backup

    /// Erstellt ein vollstaendiges Backup als JSON-Data.
    /// Beinhaltet alle Journal-Events und Audit-Eintraege.
    static func createBackup(
        journal: Journal,
        auditTrail: AuditTrail,
        brain: TheBrain
    ) -> BackupResult {
        let isoFormatter = ISO8601DateFormatter()

        // 1. Journal-Events serialisieren
        let events = journal.fetchAll()
        var jsonEvents: [[String: Any]] = []
        for event in events {
            var dict: [String: Any] = [
                "id": event.id.uuidString,
                "ts": isoFormatter.string(from: event.ts),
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

        // 2. Audit-Eintraege serialisieren
        let auditEntries = auditTrail.fetchAllEntries()
        var jsonAudit: [[String: Any]] = []
        for entry in auditEntries {
            var dict: [String: Any] = [
                "id": entry.id.uuidString,
                "timestamp": isoFormatter.string(from: entry.timestamp),
                "action": entry.action,
                "userId": entry.userId,
                "deviceId": entry.deviceId,
                "chainHash": entry.chainHash
            ]
            if let v = entry.actorType { dict["actorType"] = v }
            if let v = entry.actorId { dict["actorId"] = v }
            if let v = entry.actorName { dict["actorName"] = v }
            if let v = entry.objectType { dict["objectType"] = v }
            if let v = entry.objectId { dict["objectId"] = v }
            if let v = entry.key { dict["key"] = v }
            if let v = entry.details { dict["details"] = v }
            if let v = entry.result { dict["result"] = v }
            if let v = entry.reason { dict["reason"] = v }
            if let v = entry.ruleId { dict["ruleId"] = v }
            if let v = entry.sopId { dict["sopId"] = v }
            if let v = entry.sopVersion { dict["sopVersion"] = v }
            if let v = entry.prevHash { dict["prevHash"] = v }
            if let v = entry.role { dict["role"] = v }
            if let v = entry.policyVersion { dict["policyVersion"] = v }
            if let v = entry.isOffline { dict["isOffline"] = v }
            if let v = entry.meta { dict["meta"] = v }
            jsonAudit.append(dict)
        }

        // 3. Checksum berechnen ueber Journal+Audit Content
        let checksumPayload = serializeForChecksum(events: jsonEvents, audit: jsonAudit)
        let checksum = sha256(checksumPayload)

        // 4. Wrapper zusammenbauen
        let iMOPSVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "0"

        let wrapper: [String: Any] = [
            "format": "iMOPS-Backup",
            "formatVersion": formatVersion,
            "schemaVersion": TheBrain.schemaVersion,
            "iMOPSVersion": "\(iMOPSVersion) (\(build))",
            "createdAt": isoFormatter.string(from: Date()),
            "journal": [
                "eventCount": events.count,
                "events": jsonEvents
            ],
            "audit": [
                "entryCount": auditEntries.count,
                "entries": jsonAudit
            ],
            "checksum": checksum
        ]

        // 5. JSON erzeugen
        guard let jsonData = try? JSONSerialization.data(withJSONObject: wrapper, options: [.prettyPrinted, .sortedKeys]) else {
            return BackupResult(data: Data(), checksum: "", eventCount: 0, auditCount: 0, success: false, error: "JSON-Serialisierung fehlgeschlagen")
        }

        // 6. Audit loggen
        auditTrail.log(
            action: "BACKUP_CREATED",
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "\(events.count) Events, \(auditEntries.count) Audit-Eintraege, Schema v\(TheBrain.schemaVersion)",
            actorType: "user",
            objectType: "Backup",
            result: "OK",
            meta: "{\"checksum\":\"\(ExportSeal.shortened(checksum))\",\"eventCount\":\(events.count),\"auditCount\":\(auditEntries.count)}"
        )

        logger.debug("iMOPS-BACKUP: Erstellt — \(events.count) Events, \(auditEntries.count) Audit-Eintraege, \(jsonData.count) Bytes")

        return BackupResult(
            data: jsonData,
            checksum: checksum,
            eventCount: events.count,
            auditCount: auditEntries.count,
            success: true,
            error: nil
        )
    }

    // MARK: - Validate Backup

    /// Validiert ein Backup ohne es zu importieren.
    /// Prueft Format, Schema-Kompatibilitaet und Checksum.
    static func validateBackup(data: Data) -> BackupValidation {
        // 1. JSON parsen
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return invalidBackup("JSON konnte nicht gelesen werden")
        }

        // 2. Format pruefen
        guard let format = json["format"] as? String, format == "iMOPS-Backup" else {
            return invalidBackup("Ungueltiges Backup-Format (kein iMOPS-Backup)")
        }

        let fmtVersion = json["formatVersion"] as? Int ?? 0
        guard fmtVersion >= 1, fmtVersion <= formatVersion else {
            return invalidBackup("Unbekannte Format-Version \(fmtVersion) (erwartet: 1-\(formatVersion))")
        }

        // 3. Schema-Version pruefen
        let backupSchema = json["schemaVersion"] as? Int ?? 0

        // 4. Metadata lesen
        let iMOPSVersion = json["iMOPSVersion"] as? String ?? "unbekannt"
        let createdAt = json["createdAt"] as? String ?? "unbekannt"

        // 5. Journal + Audit Counts
        let journalDict = json["journal"] as? [String: Any] ?? [:]
        let auditDict = json["audit"] as? [String: Any] ?? [:]
        let eventCount = journalDict["eventCount"] as? Int ?? 0
        let auditCount = auditDict["entryCount"] as? Int ?? 0

        // 6. Checksum verifizieren
        let storedChecksum = json["checksum"] as? String ?? ""
        let events = journalDict["events"] as? [[String: Any]] ?? []
        let auditEntries = auditDict["entries"] as? [[String: Any]] ?? []
        let computedPayload = serializeForChecksum(events: events, audit: auditEntries)
        let computedChecksum = sha256(computedPayload)
        let checksumMatch = storedChecksum == computedChecksum

        // 7. Schema-Kompatibilitaet
        if backupSchema > TheBrain.schemaVersion {
            return BackupValidation(
                isValid: false,
                formatVersion: fmtVersion,
                schemaVersion: backupSchema,
                iMOPSVersion: iMOPSVersion,
                createdAt: createdAt,
                eventCount: eventCount,
                auditCount: auditCount,
                checksumMatch: checksumMatch,
                error: "Backup hat Schema-Version \(backupSchema), App kennt nur Version \(TheBrain.schemaVersion). Bitte App updaten."
            )
        }

        if !checksumMatch {
            return BackupValidation(
                isValid: false,
                formatVersion: fmtVersion,
                schemaVersion: backupSchema,
                iMOPSVersion: iMOPSVersion,
                createdAt: createdAt,
                eventCount: eventCount,
                auditCount: auditCount,
                checksumMatch: false,
                error: "Checksum stimmt nicht ueberein. Backup wurde moeglicherweise manipuliert."
            )
        }

        return BackupValidation(
            isValid: true,
            formatVersion: fmtVersion,
            schemaVersion: backupSchema,
            iMOPSVersion: iMOPSVersion,
            createdAt: createdAt,
            eventCount: eventCount,
            auditCount: auditCount,
            checksumMatch: true,
            error: nil
        )
    }

    // MARK: - Restore Backup

    /// Stellt ein Backup wieder her.
    /// DESTRUKTIV: Ueberschreibt alle bestehenden Journal-Events und Audit-Eintraege!
    static func restoreBackup(
        data: Data,
        modelContainer: ModelContainer,
        journal: Journal,
        auditTrail: AuditTrail,
        brain: TheBrain
    ) -> RestoreResult {
        // 1. Validieren
        let validation = validateBackup(data: data)
        guard validation.isValid else {
            return RestoreResult(success: false, eventsRestored: 0, auditEntriesRestored: 0, error: validation.error)
        }

        // 2. JSON parsen (wir wissen es ist valide)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return RestoreResult(success: false, eventsRestored: 0, auditEntriesRestored: 0, error: "JSON Parse-Fehler")
        }

        let journalDict = json["journal"] as? [String: Any] ?? [:]
        let auditDict = json["audit"] as? [String: Any] ?? [:]
        let jsonEvents = journalDict["events"] as? [[String: Any]] ?? []
        let jsonAuditEntries = auditDict["entries"] as? [[String: Any]] ?? []

        let isoFormatter = ISO8601DateFormatter()

        // 3. Bestehende Daten loeschen
        let deleteContext = ModelContext(modelContainer)

        do {
            // Journal-Events loeschen
            let eventDescriptor = FetchDescriptor<iMOPSEvent>()
            let existingEvents = try deleteContext.fetch(eventDescriptor)
            for event in existingEvents {
                deleteContext.delete(event)
            }

            // Audit-Eintraege loeschen
            let auditDescriptor = FetchDescriptor<AuditLogEntry>()
            let existingAudit = try deleteContext.fetch(auditDescriptor)
            for entry in existingAudit {
                deleteContext.delete(entry)
            }

            try deleteContext.save()
            logger.debug("iMOPS-RESTORE: Bestehende Daten geloescht (\(existingEvents.count) Events, \(existingAudit.count) Audit)")
        } catch {
            return RestoreResult(success: false, eventsRestored: 0, auditEntriesRestored: 0, error: "Fehler beim Loeschen bestehender Daten: \(error.localizedDescription)")
        }

        // 4. Journal-Events einfuegen
        var eventsRestored = 0
        let eventContext = ModelContext(modelContainer)

        for dict in jsonEvents {
            guard let idStr = dict["id"] as? String,
                  let id = UUID(uuidString: idStr),
                  let tsStr = dict["ts"] as? String,
                  let ts = isoFormatter.date(from: tsStr),
                  let typeRaw = dict["type"] as? String,
                  let eventType = iMOPSEventType(rawValue: typeRaw),
                  let path = dict["path"] as? String,
                  let userId = dict["userId"] as? String,
                  let deviceId = dict["deviceId"] as? String,
                  let seq = dict["sequenceNumber"] as? Int else {
                continue
            }

            let event = iMOPSEvent(
                id: id,
                ts: ts,
                type: eventType,
                path: path,
                value: dict["value"] as? String,
                userId: userId,
                deviceId: deviceId,
                sequenceNumber: seq
            )
            eventContext.insert(event)
            eventsRestored += 1
        }

        do {
            try eventContext.save()
        } catch {
            return RestoreResult(success: false, eventsRestored: 0, auditEntriesRestored: 0, error: "Fehler beim Einfuegen der Journal-Events: \(error.localizedDescription)")
        }

        // 5. Audit-Eintraege einfuegen
        var auditRestored = 0
        let auditContext = ModelContext(modelContainer)

        for dict in jsonAuditEntries {
            guard let idStr = dict["id"] as? String,
                  let id = UUID(uuidString: idStr),
                  let tsStr = dict["timestamp"] as? String,
                  let timestamp = isoFormatter.date(from: tsStr),
                  let action = dict["action"] as? String,
                  let userId = dict["userId"] as? String,
                  let deviceId = dict["deviceId"] as? String,
                  let chainHash = dict["chainHash"] as? String else {
                continue
            }

            let entry = AuditLogEntry(
                id: id,
                timestamp: timestamp,
                actorType: dict["actorType"] as? String,
                actorId: dict["actorId"] as? String,
                actorName: dict["actorName"] as? String,
                action: action,
                objectType: dict["objectType"] as? String,
                objectId: dict["objectId"] as? String,
                key: dict["key"] as? String,
                userId: userId,
                deviceId: deviceId,
                details: dict["details"] as? String,
                result: dict["result"] as? String,
                reason: dict["reason"] as? String,
                ruleId: dict["ruleId"] as? String,
                sopId: dict["sopId"] as? String,
                sopVersion: dict["sopVersion"] as? String,
                prevHash: dict["prevHash"] as? String,
                chainHash: chainHash,
                role: dict["role"] as? String,
                policyVersion: dict["policyVersion"] as? String,
                isOffline: dict["isOffline"] as? String,
                meta: dict["meta"] as? String
            )
            auditContext.insert(entry)
            auditRestored += 1
        }

        do {
            try auditContext.save()
        } catch {
            return RestoreResult(success: false, eventsRestored: eventsRestored, auditEntriesRestored: 0, error: "Fehler beim Einfuegen der Audit-Eintraege: \(error.localizedDescription)")
        }

        // 6. TheBrain aus Journal neu aufbauen
        let allEvents = journal.fetchAll()
        brain.rebuildFromJournal(allEvents)

        // 7. Schema-Migration falls noetig (Backup aelter als aktuelle Version)
        let backupSchema = json["schemaVersion"] as? Int ?? 0
        if backupSchema < TheBrain.schemaVersion {
            let migration = SchemaMigrator.migrateIfNeeded(brain: brain)
            logger.debug("iMOPS-RESTORE: Schema-Migration nach Restore: \(migration.fromVersion) -> \(migration.toVersion)")
        }

        // 8. Restore als Audit-Event loggen (neuer Eintrag in der wiederhergestellten Chain)
        auditTrail.log(
            action: "BACKUP_RESTORED",
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "\(eventsRestored) Events, \(auditRestored) Audit-Eintraege wiederhergestellt",
            actorType: "user",
            objectType: "Backup",
            result: "OK",
            meta: "{\"eventsRestored\":\(eventsRestored),\"auditRestored\":\(auditRestored)}"
        )

        logger.debug("iMOPS-RESTORE: Abgeschlossen — \(eventsRestored) Events, \(auditRestored) Audit-Eintraege")

        return RestoreResult(
            success: true,
            eventsRestored: eventsRestored,
            auditEntriesRestored: auditRestored,
            error: nil
        )
    }

    // MARK: - Private Helpers

    /// Erstellt einen deterministischen String aus Events und Audit fuer Checksum-Berechnung.
    private static func serializeForChecksum(events: [[String: Any]], audit: [[String: Any]]) -> String {
        // Stabile Serialisierung: sortierte Keys, kein Pretty-Print
        let eventData = (try? JSONSerialization.data(withJSONObject: events, options: [.sortedKeys])) ?? Data()
        let auditData = (try? JSONSerialization.data(withJSONObject: audit, options: [.sortedKeys])) ?? Data()
        let eventStr = String(data: eventData, encoding: .utf8) ?? ""
        let auditStr = String(data: auditData, encoding: .utf8) ?? ""
        return eventStr + "|" + auditStr
    }

    /// SHA-256 Hash eines Strings.
    private static func sha256(_ input: String) -> String {
        let data = Data(input.utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Helper fuer ungueltige Backup-Validierung.
    private static func invalidBackup(_ error: String) -> BackupValidation {
        BackupValidation(
            isValid: false,
            formatVersion: 0,
            schemaVersion: 0,
            iMOPSVersion: "unbekannt",
            createdAt: "unbekannt",
            eventCount: 0,
            auditCount: 0,
            checksumMatch: false,
            error: error
        )
    }
}
