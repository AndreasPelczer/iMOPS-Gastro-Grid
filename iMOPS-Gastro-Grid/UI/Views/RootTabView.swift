// Source: test25B (einziges Vorkommen)
//
//  RootTabView.swift
//  test25B
//
//  Created by Andreas Pelczer on 12.01.26.
//
//  Phase 6.5: Betrieb-Setup (fullScreenCover) + First-Run-Overlay
//  + Audit-Tab für ALLE Rollen (Koch braucht Hygiene-Cockpit)
//  Phase 7: Mac Catalyst – Sidebar für Director/Dispatcher, Tabs für Crew/iPhone
//  Phase D+E: Notfallplan-Tab, Guided Tour, In-App Hilfe, Notfall-Modus


import SwiftUI

// MARK: - Sidebar Navigation Items
enum SidebarItem: String, CaseIterable, Identifiable {
    case dashboard = "Dashboard"
    case mission = "Zu erledigen"
    case crew = "Mitarbeiter"
    case rca = "RCA"
    case scan = "Scan"
    case wissen = "Wissen"
    case audit = "Audit"
    case notfallplan = "Notfallplan"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .mission:  return "target"
        case .crew:     return "person.2.fill"
        case .rca:      return "pencil.and.scribble"
        case .scan:     return "viewfinder"
        case .wissen:   return "book.fill"
        case .audit:    return "checkmark.shield"
        case .notfallplan: return "exclamationmark.shield"
        case .settings: return "gearshape.fill"
        }
    }
}

/// Root Navigation: Sidebar on Mac Catalyst / iPad (Director/Dispatcher),
/// TabView on iPhone (all roles).
struct RootTabView: View {
    @Environment(AppSession.self) private var session

    @State private var showSetup = false
    @State private var showFirstRun = false
    @State private var didCheckOnboarding = false
    @State private var showGuidedTour = false
    @State private var showHelp = false

    var body: some View {
        Group {
            if #available(iOS 17.0, *), session.notfallModeActive {
                NotfallModusView()
            } else {
                #if targetEnvironment(macCatalyst)
                sidebarNavigation
                #else
                if UIDevice.current.userInterfaceIdiom == .pad
                    && (session.role == .director || session.role == .dispatcher) {
                    sidebarNavigation
                } else {
                    tabNavigation
                }
                #endif
            }
        }
        .environment(\.locale, session.locale)
        .onAppear { checkOnboarding() }
        .fullScreenCover(isPresented: $showSetup) {
            if #available(iOS 17.0, *) {
                BetriebSetupView()
                    .onDisappear {
                        let mgr = SichtbarkeitManager()
                        mgr.refresh()
                        if !mgr.firstRunDone {
                            showFirstRun = true
                        }
                    }
            }
        }
        .overlay {
            if #available(iOS 17.0, *) {
                FirstRunOverlay(isVisible: $showFirstRun)
                    .onChange(of: showFirstRun) { _, newValue in
                        if !newValue {
                            let mgr = SichtbarkeitManager()
                            mgr.markFirstRunDone()
                            // Show guided tour after first run
                            checkTour()
                        }
                    }
            }
        }
        .overlay {
            if #available(iOS 17.0, *) {
                GuidedTourOverlay(isVisible: $showGuidedTour)
            }
        }
        .sheet(isPresented: $showHelp) {
            if #available(iOS 17.0, *) {
                HelpPanelView()
            }
        }
    }

    // MARK: - Sidebar (Mac / iPad Director+Dispatcher)

    @State private var selectedItem: SidebarItem? = .dashboard

    private var sidebarNavigation: some View {
        NavigationSplitView {
            List(selection: $selectedItem) {
                ForEach(visibleSidebarItems) { item in
                    Label(item.rawValue, systemImage: item.icon)
                        .tag(item)
                }
            }
            .navigationTitle("iMOPS")
            .listStyle(.sidebar)
        } detail: {
            NavigationStack {
                detailView(for: selectedItem ?? .mission)
            }
            .overlay(alignment: .bottomTrailing) {
                if #available(iOS 17.0, *) {
                    if selectedItem == .mission {
                        QuickActionFAB()
                    }
                }
            }
        }
    }

    private var visibleSidebarItems: [SidebarItem] {
        SidebarItem.allCases.filter { item in
            switch item {
            case .dashboard:
                return true  // Alle Rollen sehen Dashboard (rollenspezifisch)
            case .crew:
                return session.role == .dispatcher || session.role == .director
            case .scan:
                #if targetEnvironment(macCatalyst)
                return false  // kein Kamera-Scan am Mac
                #else
                return true
                #endif
            default:
                return true
            }
        }
    }

    @ViewBuilder
    private func detailView(for item: SidebarItem) -> some View {
        switch item {
        case .dashboard:
            if #available(iOS 17.0, *) {
                rollenDashboard
            }
        case .mission:
            if #available(iOS 17.0, *),
               session.currentRolle == .mitarbeiter || session.currentRolle == .schichtleiter {
                MitarbeiterAufgabenView()
            } else {
                ContentView()
            }
        case .crew:
            CrewPlanningView()
        case .rca:
            RCAHubView()
        case .scan:
            #if !targetEnvironment(macCatalyst)
            VisionScanView()
            #else
            Text("Scanner ist nur auf iOS-Geräten verfügbar.")
                .foregroundColor(.secondary)
            #endif
        case .wissen:
            KnowledgeHomeView()
        case .audit:
            if #available(iOS 17.0, *) {
                AuditHubView()
            }
        case .notfallplan:
            if #available(iOS 17.0, *) {
                NotfallplanView()
            }
        case .settings:
            SettingsView()
        }
    }

    // MARK: - Tabs (iPhone / Crew)

    private var tabNavigation: some View {
        TabView {
            // Phase 7: Dashboard als erster Tab (rollenspezifisch)
            NavigationStack {
                if #available(iOS 17.0, *) {
                    rollenDashboard
                }
            }
            .tabItem {
                Label("Dashboard", systemImage: "square.grid.2x2")
            }

            NavigationStack {
                if #available(iOS 17.0, *),
                   session.currentRolle == .mitarbeiter || session.currentRolle == .schichtleiter {
                    MitarbeiterAufgabenView()
                } else {
                    ContentView()
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if #available(iOS 17.0, *) {
                    if session.currentRolle != .mitarbeiter {
                        QuickActionFAB()
                    }
                }
            }
            .tabItem {
                Label("Zu erledigen", systemImage: "target")
            }

            if session.role == .dispatcher || session.role == .director {
                NavigationStack {
                    CrewPlanningView()
                }
                .tabItem {
                    Label("Mitarbeiter", systemImage: "person.2.fill")
                }
            }

            NavigationStack {
                RCAHubView()
            }
            .tabItem {
                Label("RCA", systemImage: "pencil.and.scribble")
            }

            #if !targetEnvironment(macCatalyst)
            NavigationStack {
                VisionScanView()
            }
            .tabItem {
                Label("Scan", systemImage: "viewfinder")
            }
            #endif

            NavigationStack {
                KnowledgeHomeView()
            }
            .tabItem {
                Label("Wissen", systemImage: "book.fill")
            }

            NavigationStack {
                if #available(iOS 17.0, *) {
                    AuditHubView()
                }
            }
            .tabItem {
                Label("Audit", systemImage: "checkmark.shield")
            }

            NavigationStack {
                SettingsView()
            }
            .tabItem {
                Label("Settings", systemImage: "gearshape.fill")
            }
        }
    }

    // MARK: - Phase 7: Rollenbasiertes Dashboard

    @available(iOS 17.0, *)
    @ViewBuilder
    private var rollenDashboard: some View {
        switch session.currentRolle {
        case .dispatcher, .admin:
            DispatcherDashboardView()
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        logoutButton
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        helpButton
                    }
                }
        case .schichtleiter:
            // Schichtleiter sieht MA-Aufgaben + kann innerhalb Event umverteilen
            MitarbeiterAufgabenView()
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        logoutButton
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        helpButton
                    }
                }
        case .mitarbeiter, .none:
            MitarbeiterAufgabenView()
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        logoutButton
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        helpButton
                    }
                }
        }
    }

    private var logoutButton: some View {
        Button {
            session.logout()
        } label: {
            Label("Abmelden", systemImage: "rectangle.portrait.and.arrow.right")
        }
    }

    private var helpButton: some View {
        Button {
            showHelp = true
        } label: {
            Image(systemName: "questionmark.circle")
        }
    }

    // MARK: - Onboarding

    private func checkOnboarding() {
        guard !didCheckOnboarding else { return }
        didCheckOnboarding = true

        if #available(iOS 17.0, *) {
            let mgr = SichtbarkeitManager()
            mgr.refresh()

            if !mgr.setupComplete {
                showSetup = true
            } else if !mgr.firstRunDone {
                showFirstRun = true
            } else {
                checkTour()
            }
        }
    }

    private func checkTour() {
        if #available(iOS 17.0, *) {
            let completed: String? = TheBrain.shared.get("^TOUR.COMPLETED")
            if completed != "true" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    showGuidedTour = true
                }
            }
        }
    }
}
