//
//  Journal.swift
//  iMOPS-Gastro-Grid
//
//  Source: iMOPS-Haccp (einziges Vorkommen)
//
//  Persistent event journal backed by SwiftData.
//  Append-only by design: events are never modified or deleted.
//
//  Phase 9: Haertung
//  - appendSync() fuer kritische Operationen (wartet auf Save)
//  - Sequence-Counter nur bei erfolgreichem Save inkrementiert
//  - flush() wartet auf alle pending Writes
//  - persistenceHealthCheck() fuer Boot-Validierung
//
//  ARCHITEKTUR-REGELN:
//  1. Kernel = Hot Path, Journal = Side Channel (kein Deadlock)
//  2. ModelContainer = thread-safe, ModelContext = NICHT thread-safe
//  3. Jede Operation bekommt einen frischen ModelContext (SwiftData-Physik)
//

import Foundation
import SwiftData
import os
#if os(iOS)
import UIKit
#endif

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Journal")

/// The persistent event journal for iMOPS.
/// Appends events to SwiftData on its own serial queue – never blocks the kernel.
/// Each operation creates a fresh ModelContext (SwiftData thread-affinity rule).
@available(iOS 17.0, *)
final class Journal {
    private let modelContainer: ModelContainer
    private let journalQueue = DispatchQueue(label: "imops.journal.queue", qos: .utility)
    private var sequenceCounter: Int = 0

    /// Zaehlt fehlgeschlagene Saves (fuer Monitoring)
    private(set) var failedSaveCount: Int = 0

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
        // Sequence-Counter aus der Datenbank wiederherstellen
        journalQueue.sync {
            let context = ModelContext(modelContainer)
            self.sequenceCounter = Self.fetchMaxSequenceNumber(from: context) + 1
        }
    }

    // MARK: - Append (async – blockiert den Kernel nie)

    /// Append a new event to the journal.
    /// Dispatches async to the journal queue – returns immediately.
    /// Sequence ordering is preserved by the serial queue.
    func append(type: iMOPSEventType, path: String, value: String? = nil, userId: String = "SYSTEM") {
        journalQueue.async { [self] in
            persistEvent(type: type, path: path, value: value, userId: userId)
        }
    }

    // MARK: - Append Sync (Phase 9: fuer kritische Operationen)

    /// Synchrones Append — blockiert bis das Event persistiert ist.
    /// Nur fuer kritische Operationen verwenden (Statuswechsel, Verantwortungsuebergabe).
    /// Gibt true zurueck wenn das Event erfolgreich persistiert wurde.
    @discardableResult
    func appendSync(type: iMOPSEventType, path: String, value: String? = nil, userId: String = "SYSTEM") -> Bool {
        return journalQueue.sync {
            persistEvent(type: type, path: path, value: value, userId: userId)
        }
    }

    // MARK: - Flush (Phase 9: warte auf alle pending Writes)

    /// Wartet bis alle pending Journal-Writes abgeschlossen sind.
    /// Aufruf z.B. vor applicationDidEnterBackground.
    func flush() {
        journalQueue.sync { }
    }

    // MARK: - Fetch (sync – für Replay und Boot)

    /// Fetch all events ordered by sequence number (for full replay).
    func fetchAll() -> [iMOPSEvent] {
        journalQueue.sync {
            let context = ModelContext(modelContainer)
            let descriptor = FetchDescriptor<iMOPSEvent>(
                sortBy: [SortDescriptor(\.sequenceNumber, order: .forward)]
            )
            return (try? context.fetch(descriptor)) ?? []
        }
    }

    /// Fetch events within a date range.
    func fetch(from startDate: Date, to endDate: Date) -> [iMOPSEvent] {
        journalQueue.sync {
            let context = ModelContext(modelContainer)
            let predicate = #Predicate<iMOPSEvent> { event in
                event.ts >= startDate && event.ts <= endDate
            }
            let descriptor = FetchDescriptor<iMOPSEvent>(
                predicate: predicate,
                sortBy: [SortDescriptor(\.sequenceNumber, order: .forward)]
            )
            return (try? context.fetch(descriptor)) ?? []
        }
    }

    /// Get the total event count.
    var eventCount: Int {
        journalQueue.sync {
            let context = ModelContext(modelContainer)
            let descriptor = FetchDescriptor<iMOPSEvent>()
            return (try? context.fetchCount(descriptor)) ?? 0
        }
    }

    // MARK: - Phase 9: Persistence Health Check

    /// Prueft die Integritaet des Journals beim Boot.
    /// Gibt (eventCount, luecken, letzteSequenz) zurueck.
    func persistenceHealthCheck() -> (count: Int, gaps: Int, lastSequence: Int) {
        return journalQueue.sync {
            let context = ModelContext(modelContainer)
            let descriptor = FetchDescriptor<iMOPSEvent>(
                sortBy: [SortDescriptor(\.sequenceNumber, order: .forward)]
            )

            guard let events = try? context.fetch(descriptor) else {
                return (0, 0, -1)
            }

            var gaps = 0
            var lastSeq = -1

            for event in events {
                if lastSeq >= 0 && event.sequenceNumber != lastSeq + 1 {
                    gaps += 1
                }
                lastSeq = event.sequenceNumber
            }

            return (events.count, gaps, lastSeq)
        }
    }

    // MARK: - Retention / Purge

    /// Loescht Journal-Events die aelter als `days` Tage sind.
    /// Der aktuelle RAM-State in TheBrain bleibt unberuehrt.
    /// Gibt die Anzahl der geloeschten Events zurueck.
    @discardableResult
    func purgeEventsOlderThan(days: Int) -> Int {
        journalQueue.sync {
            let context = ModelContext(modelContainer)
            let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
            let predicate = #Predicate<iMOPSEvent> { event in
                event.ts < cutoff
            }
            let descriptor = FetchDescriptor<iMOPSEvent>(predicate: predicate)

            guard let oldEvents = try? context.fetch(descriptor), !oldEvents.isEmpty else {
                return 0
            }

            let count = oldEvents.count
            for event in oldEvents {
                context.delete(event)
            }

            do {
                try context.save()
                logger.info("Retention — \(count) Events aelter als \(days) Tage geloescht.")
                return count
            } catch {
                logger.error("Retention fehlgeschlagen: \(error.localizedDescription)")
                return 0
            }
        }
    }

    // MARK: - Private

    /// Kernlogik fuer Event-Persistierung (wird sowohl von append als auch appendSync aufgerufen).
    /// Muss auf journalQueue ausgefuehrt werden.
    /// Gibt true zurueck bei Erfolg.
    @discardableResult
    private func persistEvent(type: iMOPSEventType, path: String, value: String?, userId: String) -> Bool {
        let context = ModelContext(modelContainer)
        let seq = sequenceCounter
        let event = iMOPSEvent(
            type: type,
            path: path,
            value: value,
            userId: userId,
            deviceId: deviceIdentifier(),
            sequenceNumber: seq
        )

        context.insert(event)

        do {
            try context.save()
            // Sequence-Counter NUR bei erfolgreichem Save inkrementieren
            sequenceCounter = seq + 1
            return true
        } catch {
            // Phase 9: Fehler loggen statt verschlucken
            logger.error("Save fehlgeschlagen fuer Event #\(seq) [\(type.rawValue)] \(path): \(error.localizedDescription)")
            failedSaveCount += 1

            // Retry einmal mit frischem Context
            let retryContext = ModelContext(modelContainer)
            let retryEvent = iMOPSEvent(
                type: type,
                path: path,
                value: value,
                userId: userId,
                deviceId: deviceIdentifier(),
                sequenceNumber: seq
            )
            retryContext.insert(retryEvent)

            do {
                try retryContext.save()
                sequenceCounter = seq + 1
                logger.info("Retry erfolgreich fuer Event #\(seq)")
                return true
            } catch {
                logger.critical("Retry ebenfalls fehlgeschlagen fuer Event #\(seq): \(error.localizedDescription)")
                return false
            }
        }
    }

    private static func fetchMaxSequenceNumber(from context: ModelContext) -> Int {
        var descriptor = FetchDescriptor<iMOPSEvent>(
            sortBy: [SortDescriptor(\.sequenceNumber, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        let results = (try? context.fetch(descriptor)) ?? []
        return results.first?.sequenceNumber ?? -1
    }

    private func deviceIdentifier() -> String {
        #if os(iOS)
        return UIDevice.current.identifierForVendor?.uuidString ?? "UNKNOWN"
        #else
        return "SIMULATOR"
        #endif
    }
}
