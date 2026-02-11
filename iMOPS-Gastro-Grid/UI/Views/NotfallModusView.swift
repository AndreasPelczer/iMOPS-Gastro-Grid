//
//  NotfallModusView.swift
//  iMOPS-Gastro-Grid
//
//  Phase E: Notfall-Modus UI.
//  Vereinfachte Oberflaeche fuer Krisensituationen:
//  - Grosse Buttons fuer kritische Aktionen
//  - Papier-Fallback sofort verfuegbar
//  - Notfall-Kontakte
//  - Nur das Noetigste — kein Schnickschnack
//
//  Aktivierung: Settings > Notfall-Modus ODER automatisch bei Integritaetsverletzung
//  Deaktivierung: Manuell durch Director/Dispatcher
//

import SwiftUI

@available(iOS 17.0, *)
struct NotfallModusView: View {
    @Environment(AppSession.self) private var session

    @State private var showPapierExport = false
    @State private var papierData: Data?
    @State private var showShareSheet = false
    @State private var showDeactivateConfirm = false
    @State private var showTempEntry = false
    @State private var showCleanEntry = false
    @State private var lastTempResult: String?

    // Inline temp entry
    @State private var tempOrt = ""
    @State private var tempWert = ""
    @State private var tempTyp = "kuehlung"

    private let brain = TheBrain.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Banner
                    HStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.title)
                            .foregroundStyle(.white)
                        VStack(alignment: .leading) {
                            Text("NOTFALL-MODUS AKTIV")
                                .font(.headline.bold())
                                .foregroundStyle(.white)
                            Text("Vereinfachte Bedienung — nur kritische Funktionen")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.8))
                        }
                        Spacer()
                    }
                    .padding()
                    .background(Color.red)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    // Quick Actions
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        // Temperatur
                        NotfallActionCard(
                            icon: "thermometer.medium",
                            title: "Temperatur\nerfassen",
                            color: .blue
                        ) {
                            showTempEntry = true
                        }

                        // Reinigung
                        NotfallActionCard(
                            icon: "sparkles",
                            title: "Reinigung\neintragen",
                            color: .cyan
                        ) {
                            showCleanEntry = true
                        }

                        // Papier-Formulare
                        NotfallActionCard(
                            icon: "printer.fill",
                            title: "Papier-\nFormulare",
                            color: .orange
                        ) {
                            generatePapier()
                        }

                        // Backup
                        NotfallActionCard(
                            icon: "arrow.up.doc.fill",
                            title: "Sofort-\nBackup",
                            color: .green
                        ) {
                            createEmergencyBackup()
                        }
                    }

                    // Last action feedback
                    if let result = lastTempResult {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text(result)
                                .font(.caption)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.green.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    // Inline Temperature Entry
                    if showTempEntry {
                        VStack(spacing: 12) {
                            Text("Temperatur erfassen")
                                .font(.headline)

                            Picker("Typ", selection: $tempTyp) {
                                Text("Kuehlung").tag("kuehlung")
                                Text("Kerntemperatur").tag("kern")
                            }
                            .pickerStyle(.segmented)

                            TextField("Ort (z.B. Kuehlraum 1)", text: $tempOrt)
                                .textFieldStyle(.roundedBorder)

                            TextField("Temperatur in C", text: $tempWert)
                                .textFieldStyle(.roundedBorder)
                                .keyboardType(.decimalPad)

                            HStack {
                                Button("Abbrechen") {
                                    showTempEntry = false
                                    resetTempFields()
                                }
                                .foregroundStyle(.secondary)

                                Spacer()

                                Button("Speichern") {
                                    saveTemperature()
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(tempOrt.isEmpty || tempWert.isEmpty)
                            }
                        }
                        .padding()
                        .background(Color(.systemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(radius: 2)
                    }

                    // Notfall-Kontakte
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Notfall-Kontakte", systemImage: "phone.fill")
                            .font(.headline)

                        NotfallKontakt(rolle: "IT-Verantwortlicher", brain: brain)
                        NotfallKontakt(rolle: "Betriebsleitung", brain: brain)
                        NotfallKontakt(rolle: "HACCP-Beauftragter", brain: brain)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                    // Deactivate
                    if session.role == .director || session.role == .dispatcher {
                        Button {
                            showDeactivateConfirm = true
                        } label: {
                            Label("Notfall-Modus beenden", systemImage: "xmark.shield")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color(.systemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .foregroundStyle(.primary)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Notfall-Modus")
            .alert("Notfall-Modus beenden?", isPresented: $showDeactivateConfirm) {
                Button("Beenden") {
                    deactivateNotfallModus()
                }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Die App kehrt zur normalen Ansicht zurueck. Stellen Sie sicher, dass alle Notfall-Daten erfasst wurden.")
            }
            .sheet(isPresented: $showShareSheet) {
                if let data = papierData {
                    NotfallShareSheet(data: data)
                }
            }
        }
    }

    // MARK: - Actions

    private func saveTemperature() {
        guard let wert = Double(tempWert.replacingOccurrences(of: ",", with: ".")) else { return }

        let store = TemperatureStore()
        store.recordTemperature(
            ort: tempOrt,
            typ: tempTyp,
            wert: wert
        )

        lastTempResult = "\(tempOrt): \(String(format: "%.1f", wert)) C (\(tempTyp == "kern" ? "Kern" : "Kuehlung")) gespeichert"
        showTempEntry = false
        resetTempFields()
    }

    private func resetTempFields() {
        tempOrt = ""
        tempWert = ""
        tempTyp = "kuehlung"
    }

    private func generatePapier() {
        showPapierExport = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = PapierFallbackGenerator.generateAllForms(brain: brain)
            DispatchQueue.main.async {
                showPapierExport = false
                if result.success {
                    papierData = result.data
                    showShareSheet = true
                }
            }
        }
    }

    private func createEmergencyBackup() {
        guard let journal = brain.journal, let auditTrail = brain.auditTrail else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = BackupManager.createBackup(journal: journal, auditTrail: auditTrail, brain: brain)
            DispatchQueue.main.async {
                if result.success {
                    lastTempResult = "Backup erstellt: \(result.eventCount) Events gesichert"
                }
            }
        }
    }

    private func deactivateNotfallModus() {
        brain.set("^SYS.NOTFALL_MODUS", "false")
        brain.auditTrail?.log(
            action: "NOTFALL_MODUS_DEACTIVATED",
            userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
            details: "Notfall-Modus manuell beendet",
            actorType: "user",
            objectType: "System",
            result: "OK"
        )
    }
}

// MARK: - Action Card

private struct NotfallActionCard: View {
    let icon: String
    let title: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 32))
                    .foregroundStyle(color)

                Text(title)
                    .font(.subheadline.bold())
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .background(color.opacity(0.1))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Kontakt Row

private struct NotfallKontakt: View {
    let rolle: String
    let brain: TheBrain

    var body: some View {
        HStack {
            Text(rolle)
                .font(.subheadline)
            Spacer()
            let kontakt: String? = brain.get("^NOTFALL.KONTAKT.\(rolle)")
            Text(kontakt ?? "Nicht hinterlegt")
                .font(.caption)
                .foregroundStyle(kontakt != nil ? .primary : .tertiary)
        }
    }
}

// MARK: - Share Sheet

#if os(iOS)
private struct NotfallShareSheet: UIViewControllerRepresentable {
    let data: Data

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let filename = "iMOPS-Notfall-Formulare.pdf"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try? data.write(to: tempURL)
        return UIActivityViewController(activityItems: [tempURL], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
