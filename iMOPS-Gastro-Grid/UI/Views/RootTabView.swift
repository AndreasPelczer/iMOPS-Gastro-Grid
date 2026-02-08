// Source: test25B (einziges Vorkommen)
//
//  RootTabView.swift
//  test25B
//
//  Created by Andreas Pelczer on 12.01.26.
//
//  Phase 6.5: Betrieb-Setup (fullScreenCover) + First-Run-Overlay
//  + Audit-Tab für ALLE Rollen (Koch braucht Hygiene-Cockpit)
//


import SwiftUI

/// Root Tabs: Mission (Events), Crew, RCA, Scan, Settings.
/// Mission = Event (test25B).
struct RootTabView: View {
    @Environment(AppSession.self) private var session

    @State private var showSetup = false
    @State private var showFirstRun = false
    @State private var didCheckOnboarding = false

    var body: some View {
        TabView {
            // TAB 1: Mission Control (Events) + Quick Action FAB
            NavigationStack {
                ContentView()
            }
            .overlay(alignment: .bottomTrailing) {
                if #available(iOS 17.0, *) {
                    QuickActionFAB()
                }
            }
            .tabItem {
                Label("Zu erledigen", systemImage: "target")
            }

            // TAB 2: Crew (Planung / Zuweisung) – nur Dispatcher/Director
            if session.role == .dispatcher || session.role == .director {
                NavigationStack {
                    CrewPlanningView()
                }
                .tabItem {
                    Label("Mitarbeiter", systemImage: "person.2.fill")
                }
            }

            // TAB 3: RCA (Remote Chef Annotation) – Platzhalter für MVP
            NavigationStack {
                RCAHubView()
            }
            .tabItem {
                Label("RCA", systemImage: "pencil.and.scribble")
            }

            // TAB 4: Vision-Kit Scan – Platzhalter für MVP
            NavigationStack {
                VisionScanView()
            }
            .tabItem {
                Label("Scan", systemImage: "viewfinder")
            }

            NavigationStack {
                KnowledgeHomeView()
            }
            .tabItem {
                Label("Wissen", systemImage: "book.fill")
            }

            // TAB: Audit — Phase 6.5: für ALLE Rollen sichtbar
            // Koch braucht Zugang zum Hygiene-Cockpit.
            // Interne Sections werden in AuditHubView nach Rolle gefiltert.
            NavigationStack {
                if #available(iOS 17.0, *) {
                    AuditHubView()
                }
            }
            .tabItem {
                Label("Audit", systemImage: "checkmark.shield")
            }

            // TAB: Settings (Rolle/Sprache)
            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape.fill")
            }
        }
        .environment(\.locale, session.locale)
        // Phase 6.5: Betrieb-Setup Wizard
        .onAppear {
            guard !didCheckOnboarding else { return }
            didCheckOnboarding = true

            if #available(iOS 17.0, *) {
                let mgr = SichtbarkeitManager()
                mgr.refresh()

                if !mgr.setupComplete {
                    showSetup = true
                } else if !mgr.firstRunDone {
                    showFirstRun = true
                }
            }
        }
        .fullScreenCover(isPresented: $showSetup) {
            if #available(iOS 17.0, *) {
                BetriebSetupView()
                    .onDisappear {
                        // Nach Setup: First-Run-Overlay zeigen
                        let mgr = SichtbarkeitManager()
                        mgr.refresh()
                        if !mgr.firstRunDone {
                            showFirstRun = true
                        }
                    }
            }
        }
        // Phase 6.5: First-Run Overlay
        .overlay {
            if #available(iOS 17.0, *) {
                FirstRunOverlay(isVisible: $showFirstRun)
                    .onChange(of: showFirstRun) { _, newValue in
                        if !newValue {
                            let mgr = SichtbarkeitManager()
                            mgr.markFirstRunDone()
                        }
                    }
            }
        }
    }
}
