//
//  CloudKitBridge.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: CloudKit ↔ iMOPSEvent Brücke.
//
//  Aufgabe:
//  - iMOPSEvent → CKRecord (Push)
//  - CKRecord → iMOPSEvent (Pull)
//  - Change-Token-Management (Delta-Sync)
//
//  Warum CloudKit?
//  - Apple-native (kein eigener Server nötig)
//  - DSGVO-konform (Daten liegen in der iCloud des Users)
//  - Offline-Support eingebaut (CKOperation Queue)
//  - Kostenlos für moderate Datenmengen (Gastro-Events sind klein)
//
//  ARCHITEKTUR-REGELN:
//  1. CloudKitBridge kennt NUR iMOPSEvent — kein Zugriff auf TheBrain
//  2. Alle CK-Operationen laufen auf dem SyncEngine-Queue
//  3. Record-Type = "iMOPSEvent" — ein Flat-Record pro Event
//

import Foundation
import CloudKit
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "CloudKit")

/// CloudKit Record-Type Konstante
private let ckRecordType = "iMOPSEvent"

/// CloudKit Zone für iMOPS-Events (Custom Zone = Change-Token-Support)
let ckZoneName = "iMOPSEventZone"

/// Mapping zwischen iMOPSEvent und CloudKit CKRecord.
/// Reine Daten-Transformation — keine Seiteneffekte, kein State.
@available(iOS 17.0, *)
enum CloudKitBridge {

    // MARK: - Zone

    /// Die Custom Zone für alle iMOPS-Events.
    /// Custom Zone ist Pflicht für CKFetchRecordZoneChangesOperation (Delta-Sync).
    static let eventZoneID = CKRecordZone.ID(
        zoneName: ckZoneName,
        ownerName: CKCurrentUserDefaultName
    )

    static let eventZone = CKRecordZone(zoneID: eventZoneID)

    // MARK: - Encode (iMOPSEvent → CKRecord)

    /// Konvertiert ein lokales Event in einen CloudKit-Record.
    /// Der CKRecord.ID wird aus der Event-UUID generiert (Idempotenz).
    static func encode(_ event: iMOPSEvent) -> CKRecord {
        let recordID = CKRecord.ID(
            recordName: event.id.uuidString,
            zoneID: eventZoneID
        )
        let record = CKRecord(recordType: ckRecordType, recordID: recordID)

        record["eventId"]        = event.id.uuidString as CKRecordValue
        record["ts"]             = event.ts as CKRecordValue
        record["eventTypeRaw"]   = event.eventTypeRaw as CKRecordValue
        record["path"]           = event.path as CKRecordValue
        record["value"]          = event.value as CKRecordValue?
        record["userId"]         = event.userId as CKRecordValue
        record["deviceId"]       = event.deviceId as CKRecordValue
        record["sequenceNumber"] = event.sequenceNumber as CKRecordValue

        return record
    }

    // MARK: - Decode (CKRecord → iMOPSEvent)

    /// Konvertiert einen CloudKit-Record zurück in ein iMOPSEvent.
    /// Gibt nil zurück wenn der Record korrupt ist (fehlende Pflichtfelder).
    static func decode(_ record: CKRecord) -> iMOPSEvent? {
        guard let eventIdString = record["eventId"] as? String,
              let eventId = UUID(uuidString: eventIdString),
              let ts = record["ts"] as? Date,
              let eventTypeRaw = record["eventTypeRaw"] as? String,
              let path = record["path"] as? String,
              let userId = record["userId"] as? String,
              let deviceId = record["deviceId"] as? String,
              let sequenceNumber = record["sequenceNumber"] as? Int
        else {
            logger.error("CloudKit-Record korrupt — Pflichtfelder fehlen: \(record.recordID)")
            return nil
        }

        let value = record["value"] as? String

        return iMOPSEvent(
            id: eventId,
            ts: ts,
            type: iMOPSEventType(rawValue: eventTypeRaw) ?? .set,
            path: path,
            value: value,
            userId: userId,
            deviceId: deviceId,
            sequenceNumber: sequenceNumber
        )
    }

    // MARK: - Change Token Serialization

    /// Serialisiert einen CKServerChangeToken zu Data (für SyncMetadata-Persistenz).
    static func encodeChangeToken(_ token: CKServerChangeToken) -> Data? {
        try? NSKeyedArchiver.archivedData(
            withRootObject: token,
            requiringSecureCoding: true
        )
    }

    /// Deserialisiert Data zurück zu einem CKServerChangeToken.
    static func decodeChangeToken(_ data: Data) -> CKServerChangeToken? {
        try? NSKeyedUnarchiver.unarchivedObject(
            ofClass: CKServerChangeToken.self,
            from: data
        )
    }
}
