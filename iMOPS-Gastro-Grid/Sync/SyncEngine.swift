//
//  SyncEngine.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: Das Herzstück der Geräte-Synchronisation.
//
//  Architektur:
//  - Dritter "Side Channel" neben Journal und AuditTrail
//  - Eigene Serial Queue (kein Deadlock mit Kernel)
//  - Opportunistischer Sync: Wenn Netz da → sync, wenn nicht → warten
//  - Push: Lokale Events → CloudKit
//  - Pull: CloudKit Events → lokales Journal → Rebuild
//
//  Ablauf eines Sync-Zyklus:
//  1. Push: Alle lokalen Events ab lastPushedSequence → CloudKit
//  2. Pull: Alle neuen Remote-Events (via Change-Token) → lokal einfügen
//  3. Merge: Wenn Remote-Events reinkamen → Konflikte prüfen → Rebuild
//  4. Audit: Sync-Aktivität protokollieren
//
//  ARCHITEKTUR-REGELN:
//  1. SyncEngine liest das Journal, schreibt aber NIE direkt in TheBrain
//  2. Nach Pull: TheBrain.rebuildFromJournal() — der Kernel bleibt die Wahrheit
//  3. Kein Sync während Replay (Guard)
//  4. Alle CloudKit-Ops sind idempotent (UUID als Record-ID)
//

import Foundation
import CloudKit
import SwiftData
#if os(iOS)
import UIKit
#endif

// MARK: - Sync Status (für UI-Binding)

/// Aktueller Zustand des Sync-Service
enum SyncStatus: String {
    case idle           = "IDLE"
    case pushing        = "PUSHING"
    case pulling        = "PULLING"
    case merging        = "MERGING"
    case error          = "ERROR"
    case offline        = "OFFLINE"
    case disabled       = "DISABLED"
}

/// Zusammenfassung des letzten Sync-Zyklus
struct SyncReport {
    let timestamp: Date
    let pushedCount: Int
    let pulledCount: Int
    let conflictCount: Int
    let status: SyncStatus
    let errorMessage: String?
}

// MARK: - SyncEngine

/// Der Multi-Device Sync-Service für iMOPS.
/// Synchronisiert Events zwischen Geräten via CloudKit.
///
/// Einrichtung:
/// ```
/// let engine = SyncEngine(modelContainer: container, journal: journal)
/// engine.startAutoSync()
/// ```
@available(iOS 17.0, *)
@Observable
final class SyncEngine {

    // MARK: - Public State (UI-bindable)

    /// Aktueller Sync-Status (für das UI-Badge)
    private(set) var status: SyncStatus = .idle

    /// Anzahl lokaler Events die noch nicht gepusht sind
    private(set) var pendingPushCount: Int = 0

    /// Letzter Sync-Report (für Diagnose)
    private(set) var lastReport: SyncReport?

    // MARK: - Dependencies

    private let modelContainer: ModelContainer
    private let journal: Journal
    private let auditTrail: AuditTrail?

    // MARK: - CloudKit

    private let container: CKContainer?
    private let database: CKDatabase?

    // MARK: - Internal State

    private let syncQueue = DispatchQueue(label: "imops.sync.queue", qos: .utility)
    private var isSyncing = false
    private var autoSyncTimer: Timer?

    /// Sync-Intervall in Sekunden (Standard: 30s)
    var syncInterval: TimeInterval = 30.0

    // MARK: - Init

    /// Erstellt den SyncEngine.
    /// - Parameters:
    ///   - modelContainer: SwiftData Container (für SyncMetadata)
    ///   - journal: Das Event-Journal (Lesezugriff für Push)
    ///   - auditTrail: Optional — für Sync-Audit-Logging
    ///   - cloudKitContainerID: CloudKit Container ID (Default: automatisch)
    init(
        modelContainer: ModelContainer,
        journal: Journal,
        auditTrail: AuditTrail? = nil,
        cloudKitContainerID: String? = nil
    ) {
        self.modelContainer = modelContainer
        self.journal = journal
        self.auditTrail = auditTrail

        if let id = cloudKitContainerID {
            self.container = CKContainer(identifier: id)
            self.database = self.container?.privateCloudDatabase
        } else {
            // CKContainer.default() crasht mit NSException wenn keine
            // CloudKit-Entitlements konfiguriert sind. Sicher abfangen.
            self.container = nil
            self.database = nil
        }

        if let cid = self.container?.containerIdentifier {
            print("iMOPS-SYNC: SyncEngine initialisiert. Container: \(cid)")
        } else {
            print("iMOPS-SYNC: SyncEngine ohne CloudKit (kein Container konfiguriert). Sync deaktiviert.")
        }
    }

    // MARK: - Auto-Sync Lifecycle

    /// Startet den automatischen Sync-Timer.
    /// Ruft sync() alle `syncInterval` Sekunden auf.
    func startAutoSync() {
        guard database != nil else {
            print("iMOPS-SYNC: AutoSync uebersprungen — kein CloudKit Container.")
            return
        }
        guard autoSyncTimer == nil else {
            print("iMOPS-SYNC: AutoSync läuft bereits.")
            return
        }

        // Initiale Zone-Erstellung
        ensureZoneExists()

        // Sofort einen Sync auslösen
        sync()

        // Timer auf dem Main-Thread (für UI-Updates)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.autoSyncTimer = Timer.scheduledTimer(
                withTimeInterval: self.syncInterval,
                repeats: true
            ) { [weak self] _ in
                self?.sync()
            }
            print("iMOPS-SYNC: AutoSync gestartet (Intervall: \(self.syncInterval)s)")
        }
    }

    /// Stoppt den automatischen Sync.
    func stopAutoSync() {
        autoSyncTimer?.invalidate()
        autoSyncTimer = nil
        print("iMOPS-SYNC: AutoSync gestoppt.")
    }

    // MARK: - Manual Sync Trigger

    /// Löst einen einzelnen Sync-Zyklus aus.
    /// Kann manuell aufgerufen werden (z.B. Pull-to-Refresh).
    func sync() {
        syncQueue.async { [weak self] in
            self?.performSyncCycle()
        }
    }

    /// Aktualisiert den Pending-Push-Count (für UI-Badge).
    func refreshPendingCount() {
        syncQueue.async { [weak self] in
            guard let self else { return }
            let metadata = self.loadOrCreateMetadata()
            let allEvents = self.journal.fetchAll()
            let unsent = allEvents.filter { $0.sequenceNumber > metadata.lastPushedSequence }
            DispatchQueue.main.async {
                self.pendingPushCount = unsent.count
            }
        }
    }

    // MARK: - Core Sync Cycle

    private func performSyncCycle() {
        // Guard: CloudKit verfuegbar?
        guard database != nil else { return }
        // Guard: Kein paralleler Sync
        guard !isSyncing else {
            print("iMOPS-SYNC: Sync bereits aktiv — übersprungen.")
            return
        }

        isSyncing = true
        let cycleStart = Date()
        var pushedCount = 0
        var pulledCount = 0
        var conflictCount = 0
        var errorMsg: String?

        defer {
            isSyncing = false
            let report = SyncReport(
                timestamp: cycleStart,
                pushedCount: pushedCount,
                pulledCount: pulledCount,
                conflictCount: conflictCount,
                status: errorMsg != nil ? .error : .idle,
                errorMessage: errorMsg
            )
            DispatchQueue.main.async { [weak self] in
                self?.lastReport = report
                self?.status = report.status
            }

            // Audit-Log
            auditTrail?.log(
                action: "SYNC_CYCLE",
                userId: "SYSTEM",
                details: "Push: \(pushedCount), Pull: \(pulledCount), Konflikte: \(conflictCount)\(errorMsg.map { ", Error: \($0)" } ?? "")",
                actorType: "system",
                objectType: "SyncEngine",
                result: errorMsg != nil ? "ERROR" : "OK"
            )
        }

        // 1. Metadata laden
        let metadata = loadOrCreateMetadata()

        // 2. PUSH: Lokale Events → CloudKit
        DispatchQueue.main.async { [weak self] in
            self?.status = .pushing
        }

        let pushResult = pushLocalEvents(metadata: metadata)
        switch pushResult {
        case .success(let count):
            pushedCount = count
        case .failure(let error):
            errorMsg = "PUSH: \(error.localizedDescription)"
            updateFailureCount(metadata: metadata)
            return
        }

        // 3. PULL: CloudKit → Lokale Events
        DispatchQueue.main.async { [weak self] in
            self?.status = .pulling
        }

        let pullResult = pullRemoteEvents(metadata: metadata)
        switch pullResult {
        case .success(let events):
            pulledCount = events.count

            // 4. MERGE: Wenn neue Events reinkamen
            if !events.isEmpty {
                DispatchQueue.main.async { [weak self] in
                    self?.status = .merging
                }

                // Events ins lokale Journal einfügen
                insertRemoteEvents(events)

                // Konflikte erkennen
                let allEvents = journal.fetchAll()
                let conflicts = ConflictResolver.detectConflicts(in: allEvents)
                conflictCount = conflicts.count

                for conflict in conflicts {
                    print("iMOPS-SYNC: KONFLIKT auf \(conflict.winner.path): \(conflict.reason)")
                    auditTrail?.log(
                        action: "SYNC_CONFLICT",
                        key: conflict.winner.path,
                        userId: "SYSTEM",
                        details: conflict.reason,
                        actorType: "system",
                        objectType: "SyncEngine",
                        result: "RESOLVED"
                    )
                }

                // Rebuild: TheBrain aus dem gesamten Journal neu aufbauen
                let globalEvents = ConflictResolver.globalOrder(allEvents)
                TheBrain.shared.rebuildFromJournal(globalEvents)
                print("iMOPS-SYNC: Rebuild nach Pull abgeschlossen. \(allEvents.count) Events total.")
            }

        case .failure(let error):
            errorMsg = "PULL: \(error.localizedDescription)"
            updateFailureCount(metadata: metadata)
            return
        }

        // 5. Erfolg: Metadata aktualisieren
        updateMetadataAfterSuccess(metadata: metadata)

        // Pending-Count aktualisieren
        DispatchQueue.main.async { [weak self] in
            self?.pendingPushCount = 0
        }

        print("iMOPS-SYNC: Zyklus abgeschlossen. Push: \(pushedCount), Pull: \(pulledCount), Konflikte: \(conflictCount)")
    }

    // MARK: - Push

    /// Pusht alle noch nicht synchronisierten lokalen Events zu CloudKit.
    private func pushLocalEvents(metadata: SyncMetadata) -> Result<Int, Error> {
        let allEvents = journal.fetchAll()
        let unsent = allEvents.filter { $0.sequenceNumber > metadata.lastPushedSequence }

        guard !unsent.isEmpty else {
            print("iMOPS-SYNC: Keine neuen lokalen Events zum Pushen.")
            return .success(0)
        }

        print("iMOPS-SYNC: Pushe \(unsent.count) Events (ab Sequence \(metadata.lastPushedSequence + 1))...")

        // CKRecords erzeugen
        let records = unsent.map { CloudKitBridge.encode($0) }

        // Batch-Upload via CKModifyRecordsOperation
        let semaphore = DispatchSemaphore(value: 0)
        var pushError: Error?

        let operation = CKModifyRecordsOperation(recordsToSave: records, recordIDsToDelete: nil)
        operation.savePolicy = .ifServerRecordUnchanged
        operation.isAtomic = false  // Einzelne Fehler sollen nicht alles blockieren

        operation.modifyRecordsResultBlock = { result in
            switch result {
            case .success:
                print("iMOPS-SYNC: Push erfolgreich. \(records.count) Records gespeichert.")
            case .failure(let error):
                print("iMOPS-SYNC: Push fehlgeschlagen: \(error.localizedDescription)")
                pushError = error
            }
            semaphore.signal()
        }

        guard let database else {
            return .failure(NSError(domain: "iMOPS.Sync", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kein CloudKit Container"]))
        }
        database.add(operation)
        semaphore.wait()

        if let error = pushError {
            return .failure(error)
        }

        // lastPushedSequence aktualisieren
        if let maxSeq = unsent.map({ $0.sequenceNumber }).max() {
            updatePushedSequence(metadata: metadata, sequence: maxSeq)
        }

        return .success(unsent.count)
    }

    // MARK: - Pull

    /// Zieht neue Events von CloudKit (Delta via Change-Token).
    private func pullRemoteEvents(metadata: SyncMetadata) -> Result<[iMOPSEvent], Error> {
        let ourDeviceId = deviceIdentifier()
        let semaphore = DispatchSemaphore(value: 0)
        var pulledEvents: [iMOPSEvent] = []
        var pullError: Error?
        var newChangeToken: CKServerChangeToken?

        // Change-Token laden (für Delta-Sync)
        let previousToken: CKServerChangeToken?
        if let tokenData = metadata.changeTokenData {
            previousToken = CloudKitBridge.decodeChangeToken(tokenData)
        } else {
            previousToken = nil
        }

        // Zone-basierter Delta-Fetch
        let zoneConfig = CKFetchRecordZoneChangesOperation.ZoneConfiguration()
        zoneConfig.previousServerChangeToken = previousToken

        let operation = CKFetchRecordZoneChangesOperation(
            recordZoneIDs: [CloudKitBridge.eventZoneID],
            configurationsByRecordZoneID: [CloudKitBridge.eventZoneID: zoneConfig]
        )

        operation.recordWasChangedBlock = { _, result in
            switch result {
            case .success(let record):
                if let event = CloudKitBridge.decode(record) {
                    // Nur Events von ANDEREN Geräten sind relevant
                    if event.deviceId != ourDeviceId {
                        pulledEvents.append(event)
                    }
                }
            case .failure(let error):
                print("iMOPS-SYNC: Record-Fehler beim Pull: \(error.localizedDescription)")
            }
        }

        operation.recordZoneChangeTokensUpdatedBlock = { _, token, _ in
            newChangeToken = token
        }

        operation.recordZoneFetchResultBlock = { _, result in
            switch result {
            case .success(let (serverChangeToken, _, _)):
                newChangeToken = serverChangeToken
            case .failure(let error):
                pullError = error
            }
        }

        operation.fetchRecordZoneChangesResultBlock = { result in
            if case .failure(let error) = result {
                pullError = error
            }
            semaphore.signal()
        }

        guard let database else {
            return .failure(NSError(domain: "iMOPS.Sync", code: -1, userInfo: [NSLocalizedDescriptionKey: "Kein CloudKit Container"]))
        }
        database.add(operation)
        semaphore.wait()

        if let error = pullError {
            return .failure(error)
        }

        // Change-Token persistieren
        if let token = newChangeToken,
           let tokenData = CloudKitBridge.encodeChangeToken(token) {
            updateChangeToken(metadata: metadata, tokenData: tokenData)
        }

        print("iMOPS-SYNC: Pull abgeschlossen. \(pulledEvents.count) neue Events von anderen Geräten.")
        return .success(pulledEvents)
    }

    // MARK: - Merge

    /// Fügt Remote-Events ins lokale Journal ein.
    /// Die Events behalten ihre Original-IDs und Timestamps.
    private func insertRemoteEvents(_ events: [iMOPSEvent]) {
        let context = ModelContext(modelContainer)

        for event in events {
            // Duplikat-Check: Event mit dieser UUID schon vorhanden?
            let eventId = event.id
            let predicate = #Predicate<iMOPSEvent> { e in
                e.id == eventId
            }
            let descriptor = FetchDescriptor<iMOPSEvent>(predicate: predicate)
            let existing = (try? context.fetchCount(descriptor)) ?? 0

            guard existing == 0 else {
                print("iMOPS-SYNC: Duplikat übersprungen: \(event.id)")
                continue
            }

            context.insert(event)
        }

        do {
            try context.save()
            print("iMOPS-SYNC: \(events.count) Remote-Events ins Journal eingefügt.")
        } catch {
            print("iMOPS-SYNC-ERROR: Remote-Events konnten nicht gespeichert werden: \(error.localizedDescription)")
        }
    }

    // MARK: - Zone Setup

    /// Stellt sicher, dass unsere Custom Zone existiert.
    private func ensureZoneExists() {
        guard let database else {
            print("iMOPS-SYNC: Zone-Setup uebersprungen — kein CloudKit Container.")
            return
        }
        let semaphore = DispatchSemaphore(value: 0)

        let operation = CKModifyRecordZonesOperation(
            recordZonesToSave: [CloudKitBridge.eventZone],
            recordZoneIDsToDelete: nil
        )

        operation.modifyRecordZonesResultBlock = { result in
            switch result {
            case .success:
                print("iMOPS-SYNC: CloudKit Zone '\(ckZoneName)' bereit.")
            case .failure(let error):
                print("iMOPS-SYNC: Zone-Setup Fehler: \(error.localizedDescription)")
            }
            semaphore.signal()
        }

        database.add(operation)
        semaphore.wait()
    }

    // MARK: - Metadata Persistence

    private func loadOrCreateMetadata() -> SyncMetadata {
        let context = ModelContext(modelContainer)
        let myDeviceId = deviceIdentifier()
        let predicate = #Predicate<SyncMetadata> { m in
            m.deviceId == myDeviceId
        }
        let descriptor = FetchDescriptor<SyncMetadata>(predicate: predicate)

        if let existing = try? context.fetch(descriptor).first {
            return existing
        }

        let newMeta = SyncMetadata(deviceId: myDeviceId)
        context.insert(newMeta)
        try? context.save()
        print("iMOPS-SYNC: Neue SyncMetadata für Device \(myDeviceId) erstellt.")
        return newMeta
    }

    private func updatePushedSequence(metadata: SyncMetadata, sequence: Int) {
        let context = ModelContext(modelContainer)
        let deviceId = metadata.deviceId
        let predicate = #Predicate<SyncMetadata> { m in
            m.deviceId == deviceId
        }
        let descriptor = FetchDescriptor<SyncMetadata>(predicate: predicate)

        if let meta = try? context.fetch(descriptor).first {
            meta.lastPushedSequence = sequence
            try? context.save()
        }
    }

    private func updateChangeToken(metadata: SyncMetadata, tokenData: Data) {
        let context = ModelContext(modelContainer)
        let deviceId = metadata.deviceId
        let predicate = #Predicate<SyncMetadata> { m in
            m.deviceId == deviceId
        }
        let descriptor = FetchDescriptor<SyncMetadata>(predicate: predicate)

        if let meta = try? context.fetch(descriptor).first {
            meta.changeTokenData = tokenData
            try? context.save()
        }
    }

    private func updateMetadataAfterSuccess(metadata: SyncMetadata) {
        let context = ModelContext(modelContainer)
        let deviceId = metadata.deviceId
        let predicate = #Predicate<SyncMetadata> { m in
            m.deviceId == deviceId
        }
        let descriptor = FetchDescriptor<SyncMetadata>(predicate: predicate)

        if let meta = try? context.fetch(descriptor).first {
            meta.lastSyncDate = Date()
            meta.consecutiveFailures = 0
            try? context.save()
        }
    }

    private func updateFailureCount(metadata: SyncMetadata) {
        let context = ModelContext(modelContainer)
        let deviceId = metadata.deviceId
        let predicate = #Predicate<SyncMetadata> { m in
            m.deviceId == deviceId
        }
        let descriptor = FetchDescriptor<SyncMetadata>(predicate: predicate)

        if let meta = try? context.fetch(descriptor).first {
            meta.consecutiveFailures += 1
            try? context.save()
        }
    }

    // MARK: - Device Identity

    private func deviceIdentifier() -> String {
        #if os(iOS)
        return UIDevice.current.identifierForVendor?.uuidString ?? "UNKNOWN"
        #else
        return "SIMULATOR"
        #endif
    }
}
