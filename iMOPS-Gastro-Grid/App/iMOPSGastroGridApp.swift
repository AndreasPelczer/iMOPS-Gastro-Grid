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
//

import SwiftUI
import SwiftData
import CoreData

@main
struct iMOPSGastroGridApp: App {
    let persistenceController = PersistenceController.shared
    let brain = TheBrain.shared

    @StateObject private var eventListVM: EventListViewModel
    @State private var session = AppSession()

    init() {
        let ctx = PersistenceController.shared.container.viewContext
        _eventListVM = StateObject(wrappedValue: EventListViewModel(context: ctx))

        // Phase 7 Fix: SwiftData Persistence fuer Journal + AuditTrail aktivieren
        if #available(iOS 17.0, *) {
            if let container = try? ModelContainer(for: iMOPSEvent.self, AuditLogEntry.self) {
                brain.configure(modelContainer: container)

                // State aus Journal wiederherstellen (Crash-Recovery)
                if let events = brain.journal?.fetchAll(), !events.isEmpty {
                    brain.rebuildFromJournal(events)
                }

                // Phase 9: Boot-Validierung — Journal-Integritaet pruefen
                brain.validateBootState()
            }
        }

        // Phase 3: Warm-Start — aktive Auftraege in Kernel laden (Meier-Score)
        KernelBridge.shared.syncAllActiveJobs(from: ctx)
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
            }
        }
    }
}
