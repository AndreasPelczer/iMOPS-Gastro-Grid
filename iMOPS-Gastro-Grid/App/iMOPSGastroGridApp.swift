//
//  iMOPSGastroGridApp.swift
//  iMOPS-Gastro-Grid
//
//  Source: test25B/test25BApp.swift
//  Status: Kopiert 1:1 – Struct-Name angepasst
//
//  TODO bei Xcode-Projekt-Setup:
//  - ModelContainer für SwiftData konfigurieren (TheBrain.configure())
//  - CoreData PersistenceController bleibt vorerst für test25B-Models
//  - Multi-Device: SyncEngine + SyncMetadata registriert
//

import SwiftUI
import SwiftData
import CoreData
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "App")

@main
struct iMOPSGastroGridApp: App {
    let persistenceController = PersistenceController.shared
    let brain = TheBrain.shared

    @StateObject private var eventListVM: EventListViewModel
    @State private var session = AppSession()

    // Multi-Device Phase: Sync-Infrastruktur
    private var syncEngine: SyncEngine?
    private var networkMonitor: NetworkMonitor?

    init() {
        let ctx = PersistenceController.shared.container.viewContext
        _eventListVM = StateObject(wrappedValue: EventListViewModel(context: ctx))

        // Phase 7 Fix: SwiftData Persistence fuer Journal + AuditTrail aktivieren
        if #available(iOS 17.0, *) {
            if let container = try? ModelContainer(for: iMOPSEvent.self, AuditLogEntry.self, SyncMetadata.self) {
                brain.configure(modelContainer: container)

                // State aus Journal wiederherstellen (Crash-Recovery)
                if let events = brain.journal?.fetchAll(), !events.isEmpty {
                    brain.rebuildFromJournal(events)
                }

                // Phase C: Schema-Versionierung — Migration falls noetig
                let migration = SchemaMigrator.migrateIfNeeded(brain: brain)
                if migration.migrationsApplied > 0 {
                    logger.info("Schema-Migration: \(migration.fromVersion) → \(migration.toVersion), \(migration.migrationsApplied) Migrationen")
                }

                // Phase 9: Boot-Validierung — Journal-Integritaet pruefen
                brain.validateBootState()

                // Retention: Alte Daten im Hintergrund bereinigen
                let retentionBrain = brain
                DispatchQueue.global(qos: .utility).async {
                    let journalPurged = retentionBrain.journal?.purgeEventsOlderThan(days: 90) ?? 0
                    let auditPurged = retentionBrain.auditTrail?.archiveAndPurge(olderThanDays: 365) ?? 0
                    if journalPurged > 0 || auditPurged > 0 {
                        logger.info("Retention — \(journalPurged) Journal-Events, \(auditPurged) Audit-Eintraege bereinigt.")
                    }
                }

                // Multi-Device Phase: SyncEngine starten
                if let journal = brain.journal {
                    let engine = SyncEngine(
                        modelContainer: container,
                        journal: journal,
                        auditTrail: brain.auditTrail
                    )
                    let monitor = NetworkMonitor()

                    // Sync bei Reconnect triggern
                    monitor.onReconnect = { [weak engine] in
                        engine?.sync()
                    }

                    // AutoSync starten
                    engine.startAutoSync()

                    self.syncEngine = engine
                    self.networkMonitor = monitor

                    logger.info("Multi-Device SyncEngine gestartet.")
                }
            }
        }

        // Phase 3: Warm-Start — aktive Auftraege in Kernel laden (Meier-Score)
        KernelBridge.shared.syncAllActiveJobs(from: ctx)

        // Paket 1 Phase A: Alle Employees + Events in Brain laden
        // Damit Kernel-native Views (Dispatcher, Verantwortlicher, Uebergabe) sofort Daten haben.
        if #available(iOS 17.0, *) {
            BootLoader.warmUp(context: ctx)
        }
    }

    // Phase 9: Journal flushen wenn App in Background geht
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if session.isLoggedIn {
                    RootTabView()
                } else {
                    if #available(iOS 17.0, *) {
                        LoginView()
                    }
                }
            }
            .environment(\.managedObjectContext, persistenceController.container.viewContext)
            .environmentObject(eventListVM)
            .environment(session)
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .background {
                brain.flushJournal()
                // Multi-Device: Letzten Sync-Push vor Background auslösen
                syncEngine?.sync()
            }
        }
    }
}
