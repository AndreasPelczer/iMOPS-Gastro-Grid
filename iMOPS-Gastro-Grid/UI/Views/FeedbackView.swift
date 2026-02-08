//
//  FeedbackView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 6: Beta-Vorbereitung — Feedback + Diagnose-Export.
//  Zeigt App-Info, erlaubt Feedback-Text und exportiert Diagnose-Log.
//

import SwiftUI

@available(iOS 17.0, *)
struct FeedbackView: View {
    private let brain = TheBrain.shared

    @State private var feedbackText = ""
    @State private var showShareSheet = false
    @State private var diagnosticContent = ""

    var body: some View {
        List {
            // App-Info
            Section {
                LabeledContent("iMOPS Version") {
                    Text(HACCPExporter.iMOPSVersion)
                        .font(.caption.monospaced())
                }
                LabeledContent("TheBrain Keys") {
                    Text("\(brain.allKeys().count)")
                        .font(.caption.monospaced())
                }
                LabeledContent("Audit-Eintraege") {
                    Text("\(brain.auditTrail?.entryCount ?? 0)")
                        .font(.caption.monospaced())
                }
                if let lastCheck = IntegrityVerifier.loadLastCheckResult() {
                    LabeledContent("Integritaet") {
                        HStack(spacing: 4) {
                            Image(systemName: lastCheck.isValid
                                ? "checkmark.circle.fill"
                                : "xmark.circle.fill")
                                .foregroundStyle(lastCheck.isValid
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : Color(red: 0.91, green: 0.35, blue: 0.24))
                            Text(lastCheck.isValid ? "OK" : "Fehler")
                                .font(.caption)
                        }
                    }
                }
            } header: {
                Text("App-Info")
            }

            // Feedback Input
            Section {
                TextField("Dein Feedback...", text: $feedbackText, axis: .vertical)
                    .lineLimit(4...8)
            } header: {
                Text("Feedback")
            } footer: {
                Text("Feedback wird zusammen mit dem Diagnose-Log exportiert.")
                    .font(.caption2)
            }

            // Export
            Section {
                Button {
                    generateDiagnostic()
                    showShareSheet = true
                } label: {
                    Label("Diagnose-Log exportieren", systemImage: "square.and.arrow.up")
                }
            } footer: {
                Text("Exportiert anonymisierte App-Diagnose fuer Support-Anfragen. Keine personenbezogenen Daten enthalten.")
                    .font(.caption2)
            }
        }
        .navigationTitle("Feedback")
        .sheet(isPresented: $showShareSheet) {
            ShareSheet(content: diagnosticContent)
        }
    }

    private func generateDiagnostic() {
        let df = ISO8601DateFormatter()
        var lines: [String] = []

        lines.append("iMOPS Gastro-Grid Diagnose-Report")
        lines.append("==================================")
        lines.append("Version: \(HACCPExporter.iMOPSVersion)")
        lines.append("Datum: \(df.string(from: Date()))")
        lines.append("")

        lines.append("TheBrain Keys: \(brain.allKeys().count)")
        lines.append("Audit-Eintraege: \(brain.auditTrail?.entryCount ?? 0)")

        if let firstDate = brain.auditTrail?.firstEntryDate {
            lines.append("Audit seit: \(df.string(from: firstDate))")
        }

        if let lastCheck = IntegrityVerifier.loadLastCheckResult() {
            lines.append("Integritaet: \(lastCheck.isValid ? "OK" : "FEHLER")")
            lines.append("Letzter Check: \(df.string(from: lastCheck.date))")
        }

        // Key-Verteilung nach Prefix
        let allKeys = brain.allKeys()
        let prefixes = ["^TEMPERATUR", "^REINIGUNG", "^LIEFERANT",
                        "^SCHAEDLING", "^ALLERGEN", "^NAV"]
        lines.append("")
        lines.append("Key-Verteilung:")
        for p in prefixes {
            let count = allKeys.filter { $0.hasPrefix(p) }.count
            lines.append("  \(p): \(count)")
        }

        if !feedbackText.isEmpty {
            lines.append("")
            lines.append("Feedback:")
            lines.append(feedbackText)
        }

        diagnosticContent = lines.joined(separator: "\n")
    }
}
