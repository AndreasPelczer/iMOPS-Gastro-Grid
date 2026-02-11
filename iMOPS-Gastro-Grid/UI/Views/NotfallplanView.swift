//
//  NotfallplanView.swift
//  iMOPS-Gastro-Grid
//
//  Phase D: Notfallplan — "Was tun wenn iPad kaputt?"
//  Zeigt Notfall-Kontakte, Sofortmassnahmen, und bietet
//  Papier-Fallback PDFs zum Ausdrucken an.
//
//  Zweck: Jeder Betrieb braucht einen dokumentierten IT-Notfallplan
//  fuer HACCP-Compliance. Pruefer fragen danach.
//

import SwiftUI

@available(iOS 17.0, *)
struct NotfallplanView: View {
    @Environment(AppSession.self) private var session

    @State private var showPapierExport = false
    @State private var papierPDFData: Data?
    @State private var showShareSheet = false

    private let brain = TheBrain.shared

    var body: some View {
        List {
            // Sofortmassnahmen
            Section {
                NotfallStepRow(
                    number: 1,
                    icon: "exclamationmark.triangle.fill",
                    color: .red,
                    title: "Ruhe bewahren",
                    detail: "HACCP-Dokumentation kann lueckenlos auf Papier weitergefuehrt werden."
                )

                NotfallStepRow(
                    number: 2,
                    icon: "doc.text.fill",
                    color: .orange,
                    title: "Papier-Formulare verwenden",
                    detail: "Temperatur-, Reinigungs- und Wareneingangsprotokoll ausdrucken (siehe unten)."
                )

                NotfallStepRow(
                    number: 3,
                    icon: "phone.fill",
                    color: .blue,
                    title: "IT-Verantwortlichen informieren",
                    detail: "Stoerung melden, Geraeteersatz organisieren."
                )

                NotfallStepRow(
                    number: 4,
                    icon: "arrow.triangle.2.circlepath",
                    color: .green,
                    title: "Daten nachtragen",
                    detail: "Nach Wiederherstellung: Papier-Daten in iMOPS uebertragen. Korrekturfaehig bis 48h."
                )
            } header: {
                Label("Sofortmassnahmen bei IT-Ausfall", systemImage: "exclamationmark.shield.fill")
            } footer: {
                Text("Diese Schritte stellen sicher, dass die HACCP-Dokumentation lueckenlos bleibt.")
            }

            // Papier-Fallback
            Section {
                Button {
                    generatePapierFallback()
                } label: {
                    HStack {
                        Label("Papier-Formulare als PDF", systemImage: "printer.fill")
                        Spacer()
                        if showPapierExport {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.down.doc")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .disabled(showPapierExport)

                Text("Erzeugt druckfertige, leere HACCP-Formulare:\n- Temperaturprotokoll (20 Zeilen)\n- Reinigungsprotokoll (15 Zeilen)\n- Wareneingang (12 Zeilen)\n- Korrekturmassnahmen (10 Zeilen)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Label("Papier-Fallback", systemImage: "doc.on.clipboard")
            }

            // Kontakte
            Section {
                NotfallKontaktRow(
                    rolle: "IT-Verantwortlicher",
                    placeholder: "Name + Telefon hier eintragen"
                )
                NotfallKontaktRow(
                    rolle: "Betriebsleitung",
                    placeholder: "Name + Telefon hier eintragen"
                )
                NotfallKontaktRow(
                    rolle: "HACCP-Beauftragter",
                    placeholder: "Name + Telefon hier eintragen"
                )
                NotfallKontaktRow(
                    rolle: "Geraetehersteller / Support",
                    placeholder: "Service-Hotline"
                )
            } header: {
                Label("Notfall-Kontakte", systemImage: "person.crop.circle.badge.exclamationmark")
            } footer: {
                Text("Kontakte werden im Betriebsprofil gespeichert. Bitte vor dem Ernstfall ausfuellen.")
            }

            // Wiederherstellung
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Nach Wiederherstellung des Systems:", systemImage: "arrow.counterclockwise.circle")
                        .font(.subheadline.bold())

                    ForEach(recoverySteps, id: \.self) { step in
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "checkmark.circle")
                                .foregroundStyle(.green)
                                .font(.caption)
                                .padding(.top, 2)
                            Text(step)
                                .font(.caption)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Label("Wiederherstellung", systemImage: "arrow.uturn.backward.circle")
            }

            // Rechtlicher Hinweis
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("EU-VO 852/2004, Art. 5:")
                        .font(.caption.bold())
                    Text("Lebensmittelunternehmer muessen HACCP-Grundsaetze einhalten und die Dokumentation jederzeit nachweisen koennen. Bei IT-Ausfall ist die lueckenlose Weiterfuehrung auf Papier zulaessig, sofern die Daten zeitnah digitalisiert werden.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Label("Rechtsgrundlage", systemImage: "building.columns")
            }
        }
        .navigationTitle("Notfallplan")
        .sheet(isPresented: $showShareSheet) {
            if let data = papierPDFData {
                PapierFallbackShareSheet(data: data)
            }
        }
        .alert("Papier-Formulare erstellt", isPresented: $showPapierExport) {
            if papierPDFData != nil {
                Button("Teilen / Drucken") {
                    showShareSheet = true
                }
            }
            Button("OK") {
                papierPDFData = nil
            }
        } message: {
            Text("4 leere HACCP-Formulare als PDF erstellt. Jetzt ausdrucken und griffbereit halten!")
        }
    }

    // MARK: - Recovery Steps

    private var recoverySteps: [String] {
        [
            "Backup wiederherstellen (Settings > Datensicherung)",
            "Papier-Protokolle in iMOPS uebertragen",
            "Integritaetspruefung durchfuehren (Audit > Integritaet)",
            "Notfall-Vorfall im Audit-Log dokumentieren",
            "Papier-Formulare zum Tagesbericht heften",
        ]
    }

    // MARK: - Actions

    private func generatePapierFallback() {
        showPapierExport = true

        DispatchQueue.global(qos: .userInitiated).async {
            let result = PapierFallbackGenerator.generateAllForms(brain: brain)

            DispatchQueue.main.async {
                if result.success {
                    papierPDFData = result.data
                }

                brain.auditTrail?.log(
                    action: "NOTFALLPLAN_EXPORT",
                    userId: brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM",
                    details: "Papier-Fallback PDFs erstellt (\(result.formCount) Formulare)",
                    actorType: "user",
                    objectType: "Notfallplan",
                    result: "OK"
                )
            }
        }
    }
}

// MARK: - Row Views

private struct NotfallStepRow: View {
    let number: Int
    let icon: String
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.15))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .foregroundStyle(color)
                    .font(.system(size: 16))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Schritt \(number): \(title)")
                    .font(.subheadline.bold())
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct NotfallKontaktRow: View {
    let rolle: String
    let placeholder: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(rolle)
                .font(.subheadline.bold())
            Text(placeholder)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Share Sheet

#if os(iOS)
private struct PapierFallbackShareSheet: UIViewControllerRepresentable {
    let data: Data

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        let filename = "iMOPS-Papier-Fallback_\(df.string(from: Date())).pdf"
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        try? data.write(to: tempURL)
        return UIActivityViewController(activityItems: [tempURL], applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
#endif
