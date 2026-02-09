//
//  SyncMetadata.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: Sync-Zustand pro Gerät.
//  Persistiert via SwiftData — überlebt App-Neustarts.
//
//  Speichert:
//  - Bis zu welcher Sequence wir gepusht haben
//  - Den CloudKit Change-Token (für Delta-Pulls)
//  - Wann der letzte Sync war
//
//  ARCHITEKTUR-REGEL:
//  SyncMetadata gehört dem SyncEngine — niemand sonst schreibt hier.
//

import Foundation
import SwiftData

/// Persistenter Sync-Zustand für den Multi-Device-Service.
/// Pro Gerät existiert genau ein Eintrag (deviceId = Primary Key).
@available(iOS 17.0, *)
@Model
class SyncMetadata {
    /// Unsere eigene Device-ID (identifierForVendor)
    @Attribute(.unique) var deviceId: String

    /// Letztes erfolgreich gepushtes Event (lokale Sequence-Nummer).
    /// Alles bis einschließlich dieser Sequence ist in der Cloud.
    var lastPushedSequence: Int

    /// CloudKit Server Change Token (serialisiert als Data).
    /// Damit wir beim Pull nur NEUE Records holen, nicht alles.
    var changeTokenData: Data?

    /// Zeitpunkt des letzten erfolgreichen Sync-Zyklus.
    var lastSyncDate: Date?

    /// Anzahl fehlgeschlagener Sync-Versuche in Folge.
    /// Reset auf 0 nach erfolgreichem Sync.
    var consecutiveFailures: Int

    init(
        deviceId: String,
        lastPushedSequence: Int = -1,
        changeTokenData: Data? = nil,
        lastSyncDate: Date? = nil,
        consecutiveFailures: Int = 0
    ) {
        self.deviceId = deviceId
        self.lastPushedSequence = lastPushedSequence
        self.changeTokenData = changeTokenData
        self.lastSyncDate = lastSyncDate
        self.consecutiveFailures = consecutiveFailures
    }
}
