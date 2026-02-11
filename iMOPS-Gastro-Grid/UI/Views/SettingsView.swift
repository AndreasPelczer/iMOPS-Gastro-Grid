// Source: test25B (einziges Vorkommen)
//
//  SettingsView.swift
//  test25B
//
//  Created by Andreas Pelczer on 12.01.26.
//
//  Phase 6.6: PIN-Schutz beim Rollenwechsel + Audit-Logging.
//


import SwiftUI

struct SettingsView: View {
    @Environment(AppSession.self) private var session

    // Multi-Device Sync (optional — nil wenn nicht initialisiert)
    var syncEngine: SyncEngine?
    var networkMonitor: NetworkMonitor?

    // PIN state
    @State private var showPINAlert = false
    @State private var showPINSetup = false
    @State private var pendingRole: AppSession.Role?
    @State private var pinInput = ""
    @State private var pinSetupInput = ""
    @State private var pinSetupConfirm = ""
    @State private var pinError = false
    @State private var showPINRemoveConfirm = false
    @State private var showResetConfirm = false
    @State private var showResetFinalConfirm = false
    @State private var resetDone = false
    @State private var showReloadDone = false
    @State private var reloadCount = 0
    @State private var showDemoLoaded = false
    @State private var demoJobCount = 0
    @State private var showRetentionConfirm = false
    @State private var showRetentionDone = false
    @State private var retentionSummary = ""

    private let brain = TheBrain.shared

    var body: some View {
        @Bindable var session = session
        Form {
            Section("Rolle") {
                ForEach(AppSession.Role.allCases) { role in
                    Button {
                        selectRole(role)
                    } label: {
                        HStack {
                            Label(role.title, systemImage: role.sfSymbol)
                                .foregroundStyle(session.role == role ? .primary : .secondary)
                            Spacer()
                            if session.role == role {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Color(red: 0.30, green: 0.69, blue: 0.31))
                            }
                            if role != .crew && hasPIN {
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            // PIN-Schutz
            Section("Sicherheit") {
                if hasPIN {
                    HStack {
                        Label("PIN-Schutz", systemImage: "lock.shield")
                        Spacer()
                        Text("Aktiv")
                            .font(.caption)
                            .foregroundStyle(Color(red: 0.30, green: 0.69, blue: 0.31))
                    }

                    Button("PIN ändern") {
                        pinSetupInput = ""
                        pinSetupConfirm = ""
                        showPINSetup = true
                    }

                    Button("PIN entfernen", role: .destructive) {
                        showPINRemoveConfirm = true
                    }
                } else {
                    Button {
                        pinSetupInput = ""
                        pinSetupConfirm = ""
                        showPINSetup = true
                    } label: {
                        Label("PIN einrichten", systemImage: "lock.open")
                    }

                    Text("Schützt den Wechsel zu Dispatcher und Director.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Sprache") {
                Picker("Language", selection: $session.languageCode) {
                    Text("Deutsch").tag("de")
                    Text("English").tag("en")
                    Text("Español").tag("es")
                    Text("العربية").tag("ar")
                }
            }

            // Multi-Device Sync
            if #available(iOS 17.0, *) {
                if let engine = syncEngine, let network = networkMonitor {
                    Section("Multi-Device Sync") {
                        NavigationLink {
                            SyncDashboardView(engine: engine, network: network)
                        } label: {
                            HStack {
                                Label("Geräte-Sync", systemImage: "arrow.triangle.2.circlepath")
                                Spacer()
                                SyncStatusBadge(engine: engine, network: network)
                            }
                        }
                    }
                }
            }

            if #available(iOS 17.0, *) {
                Section("Feedback & Diagnose") {
                    NavigationLink {
                        SystemDiagnosticView()
                    } label: {
                        Label("Systemdiagnose", systemImage: "stethoscope")
                    }

                    NavigationLink {
                        FeedbackView()
                    } label: {
                        Label("Feedback & Diagnose", systemImage: "envelope")
                    }
                }
            }

            // Phase 7.0: Logout
            if session.isLoggedIn {
                Section {
                    HStack {
                        if let name = session.currentUserName {
                            Label("Eingeloggt als: \(name)", systemImage: "person.circle.fill")
                                .font(.subheadline)
                        }
                        Spacer()
                        if let rolle = session.currentRolle {
                            Text(rolle.displayName)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.15))
                                .clipShape(Capsule())
                        }
                    }

                    Button("Abmelden", role: .destructive) {
                        session.logout()
                    }
                }
            }

            // Datenpflege / Retention
            if #available(iOS 17.0, *) {
                Section("Datenpflege") {
                    HStack {
                        Text("Journal-Events")
                        Spacer()
                        Text("\(brain.journal?.eventCount ?? 0)")
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        Text("Audit-Eintraege")
                        Spacer()
                        Text("\(brain.auditTrail?.entryCount ?? 0)")
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        showRetentionConfirm = true
                    } label: {
                        Label("Alte Daten bereinigen", systemImage: "trash.slash")
                    }

                    Text("Loescht Journal-Events (> 90 Tage), Audit-Eintraege (> 365 Tage) und PRP-Messwerte (> 180 Tage). Der aktuelle Betriebszustand bleibt erhalten.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // Testzeitraum: System-Reset + Stammdaten nachladen
            Section {
                if #available(iOS 17.0, *) {
                    Button {
                        let ctx = PersistenceController.shared.container.viewContext
                        BootLoader.syncLexikon(context: ctx)
                        BootLoader.syncProducts(context: ctx)
                        let lexCount = TheBrain.shared.keys(prefix: "^LEXIKON.").count
                        let prodCount = TheBrain.shared.keys(prefix: "^PRODUKT.").count
                        reloadCount = lexCount + prodCount
                        showReloadDone = true
                    } label: {
                        Label("Stammdaten neu laden", systemImage: "arrow.down.doc")
                    }

                    Text("Laedt Lexikon und Produkte aus der Datenbank neu in den Arbeitsspeicher. Nuetzlich nach einem Reset.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Button {
                    if #available(iOS 17.0, *) {
                        demoJobCount = DebugSeeder.seedDemoData()
                    }
                    showDemoLoaded = true
                } label: {
                    Label("Demodaten laden", systemImage: "tray.and.arrow.down")
                }

                Text("Legt einen kompletten Kantine-Arbeitstag an (Suppe, Salatbueffet, Schnitzel & Pommes, Schokopudding) mit MEP/SOP-Checklisten. Ideal zum Ausprobieren nach einem Reset.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button(role: .destructive) {
                    showResetConfirm = true
                } label: {
                    Label("Alle Daten zuruecksetzen", systemImage: "arrow.counterclockwise")
                }

                Text("Loescht alle Auftraege, Einsaetze, Mitarbeiter, Produkte und Testdaten. Nur fuer den Testzeitraum.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Testzeitraum")
            }

            Section {
                Text("Mission = Event (CoreData). Crew/RCA/Scan sind als MVP-Platzhalter angebunden und werden als nächstes gefüllt.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        // PIN-Eingabe Alert
        .alert("PIN eingeben", isPresented: $showPINAlert) {
            SecureField("4-stellige PIN", text: $pinInput)
                .keyboardType(.numberPad)
            Button("OK") {
                verifyPIN()
            }
            Button("Abbrechen", role: .cancel) {
                pinInput = ""
                pendingRole = nil
            }
        } message: {
            if pinError {
                Text("Falsche PIN. Versuch es nochmal.")
            } else {
                Text("PIN für Rollenwechsel eingeben.")
            }
        }
        // PIN-Setup Sheet
        .sheet(isPresented: $showPINSetup) {
            PINSetupSheet(
                pinInput: $pinSetupInput,
                pinConfirm: $pinSetupConfirm,
                onSave: { pin in
                    savePIN(pin)
                    showPINSetup = false
                },
                onCancel: {
                    showPINSetup = false
                }
            )
        }
        // PIN-Entfernen Bestätigung
        .alert("PIN entfernen?", isPresented: $showPINRemoveConfirm) {
            Button("Entfernen", role: .destructive) {
                removePIN()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Rollenwechsel ist dann ohne PIN möglich.")
        }
        // Reset Schritt 1
        .alert("Alle Daten zuruecksetzen?", isPresented: $showResetConfirm) {
            Button("Ja, wirklich alles loeschen", role: .destructive) {
                showResetFinalConfirm = true
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("ACHTUNG: Alle Auftraege, Events, Einsaetze, Mitarbeiter, Produkte und Lexikon-Eintraege werden unwiderruflich geloescht.")
        }
        // Reset Schritt 2 (finale Bestaetigung)
        .alert("Letzte Warnung", isPresented: $showResetFinalConfirm) {
            Button("Endgueltig loeschen", role: .destructive) {
                brain.resetAllData()
                session.logout()
                resetDone = true
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Dieser Vorgang kann nicht rueckgaengig gemacht werden. Alle Daten sind danach weg.")
        }
        .alert("Reset abgeschlossen", isPresented: $resetDone) {
            Button("OK") {}
        } message: {
            Text("Alle Daten wurden geloescht. Die App ist jetzt im Ausgangszustand.")
        }
        .alert("Stammdaten geladen", isPresented: $showReloadDone) {
            Button("OK") {}
        } message: {
            Text("\(reloadCount) Eintraege (Lexikon + Produkte) wurden neu geladen.")
        }
        .alert("Demodaten geladen", isPresented: $showDemoLoaded) {
            Button("OK") {}
        } message: {
            if demoJobCount > 0 {
                Text("Kantine-Arbeitstag mit \(demoJobCount) Auftraegen wurde angelegt. Viel Spass beim Ausprobieren!")
            } else {
                Text("Fehler beim Laden der Demodaten.")
            }
        }
        // Datenpflege Bestaetigung
        .alert("Alte Daten bereinigen?", isPresented: $showRetentionConfirm) {
            Button("Bereinigen") {
                performRetention()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Journal > 90 Tage, Audit > 365 Tage, Temperatur/Reinigung > 180 Tage. Der aktuelle Betriebszustand bleibt erhalten.")
        }
        .alert("Bereinigung abgeschlossen", isPresented: $showRetentionDone) {
            Button("OK") {}
        } message: {
            Text(retentionSummary)
        }
        .onAppear {
            // Rolle in TheBrain schreiben (für Audit)
            brain.set("^NAV.ACTIVE_ROLE", session.role.rawValue, audit: false)
        }
    }

    // MARK: - PIN Logic

    private var hasPIN: Bool {
        let pin: String? = brain.get("^SECURITY.PIN")
        return pin != nil && !(pin?.isEmpty ?? true)
    }

    private var storedPIN: String? {
        brain.get("^SECURITY.PIN")
    }

    private func selectRole(_ role: AppSession.Role) {
        guard role != session.role else { return }

        // PIN nur nötig bei Aufstieg (crew → dispatcher/director)
        if role != .crew && hasPIN && session.role.level < role.level {
            pendingRole = role
            pinInput = ""
            pinError = false
            showPINAlert = true
        } else {
            commitRoleChange(to: role)
        }
    }

    private func verifyPIN() {
        guard let pending = pendingRole else { return }

        if pinInput == storedPIN {
            commitRoleChange(to: pending)
            pinInput = ""
            pendingRole = nil
            pinError = false
        } else {
            // Falsche PIN → Audit loggen
            if #available(iOS 17.0, *) {
                brain.auditTrail?.log(
                    action: "ROLE_CHANGE_DENIED",
                    userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
                    details: "\(session.role.rawValue) → \(pending.rawValue): PIN falsch",
                    actorType: "user",
                    result: "DENIED",
                    reason: "PIN mismatch"
                )
            }
            pinError = true
            pinInput = ""
            // Alert erneut zeigen
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                showPINAlert = true
            }
        }
    }

    private func commitRoleChange(to newRole: AppSession.Role) {
        let oldRole = session.role
        session.role = newRole

        // In TheBrain schreiben (für Audit-Auto-Populate)
        brain.set("^NAV.ACTIVE_ROLE", newRole.rawValue, audit: false)

        // ROLE_CHANGE im Audit-Trail loggen
        if #available(iOS 17.0, *) {
            brain.auditTrail?.log(
                action: "ROLE_CHANGE",
                userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
                details: "\(oldRole.rawValue) → \(newRole.rawValue)",
                actorType: "user",
                objectType: "AppSession",
                result: "OK"
            )
        }

        print("iMOPS-SETTINGS: Rolle geändert: \(oldRole.rawValue) → \(newRole.rawValue)")
    }

    private func savePIN(_ pin: String) {
        brain.set("^SECURITY.PIN", pin, audit: false)

        if #available(iOS 17.0, *) {
            brain.auditTrail?.log(
                action: "PIN_SET",
                userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
                details: "PIN eingerichtet/geändert",
                actorType: "user",
                objectType: "Security",
                result: "OK"
            )
        }
    }

    private func performRetention() {
        var parts: [String] = []

        if #available(iOS 17.0, *) {
            let journalPurged = brain.journal?.purgeEventsOlderThan(days: 90) ?? 0
            if journalPurged > 0 { parts.append("\(journalPurged) Journal-Events") }

            let auditPurged = brain.auditTrail?.archiveAndPurge(olderThanDays: 365) ?? 0
            if auditPurged > 0 { parts.append("\(auditPurged) Audit-Eintraege") }

            let tempStore = TemperatureStore()
            let tempPurged = tempStore.purgeOldRecords(olderThanDays: 180)
            if tempPurged > 0 { parts.append("\(tempPurged) Temperatur-Messwerte") }

            let cleanStore = CleaningStore()
            let cleanPurged = cleanStore.purgeOldRecords(olderThanDays: 180)
            if cleanPurged > 0 { parts.append("\(cleanPurged) Reinigungs-Records") }
        }

        if parts.isEmpty {
            retentionSummary = "Keine alten Daten gefunden. Alles aktuell."
        } else {
            retentionSummary = "Bereinigt: " + parts.joined(separator: ", ") + "."
        }
        showRetentionDone = true
    }

    private func removePIN() {
        brain.kill("^SECURITY.PIN", audit: false)

        if #available(iOS 17.0, *) {
            brain.auditTrail?.log(
                action: "PIN_REMOVED",
                userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
                details: "PIN entfernt",
                actorType: "user",
                objectType: "Security",
                result: "OK"
            )
        }
    }
}

// MARK: - PIN Setup Sheet

private struct PINSetupSheet: View {
    @Binding var pinInput: String
    @Binding var pinConfirm: String
    let onSave: (String) -> Void
    let onCancel: () -> Void

    @State private var showMismatch = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Neue PIN") {
                    SecureField("4-stellige PIN", text: $pinInput)
                        .keyboardType(.numberPad)
                }

                Section("PIN bestätigen") {
                    SecureField("PIN wiederholen", text: $pinConfirm)
                        .keyboardType(.numberPad)
                }

                if showMismatch {
                    Section {
                        Text("PINs stimmen nicht überein.")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("PIN einrichten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        if pinInput.count >= 4 && pinInput == pinConfirm {
                            onSave(pinInput)
                        } else {
                            showMismatch = true
                        }
                    }
                    .disabled(pinInput.count < 4)
                }
            }
        }
    }
}
