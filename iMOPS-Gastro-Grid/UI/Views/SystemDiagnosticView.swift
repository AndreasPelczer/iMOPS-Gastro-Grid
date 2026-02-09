//
//  SystemDiagnosticView.swift
//  iMOPS-Gastro-Grid
//
//  Der Überprüfungsknopf.
//  Ein Druck — alles wird getestet.
//
//  Zeigt:
//  - Grüne/Gelbe/Rote Ampel pro Test
//  - Gesamtstatus oben
//  - Details aufklappbar
//  - Vollständiger Report exportierbar
//

import SwiftUI

@available(iOS 17.0, *)
struct SystemDiagnosticView: View {
    @State private var report: DiagnosticReport?
    @State private var isRunning = false
    @State private var showFullReport = false

    var body: some View {
        List {
            // Header: Gesamtstatus
            Section {
                if let report {
                    HStack(spacing: 12) {
                        Image(systemName: report.allPassed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(report.allPassed
                                ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                : report.criticalCount > 0
                                    ? Color(red: 0.91, green: 0.35, blue: 0.24)
                                    : .orange)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(report.allPassed ? "System OK" : "\(report.failedCount) Problem\(report.failedCount == 1 ? "" : "e") gefunden")
                                .font(.headline)

                            Text("\(report.checks.count) Tests in \(String(format: "%.0f", report.duration * 1000))ms")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                } else {
                    HStack {
                        Image(systemName: "stethoscope")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)

                        VStack(alignment: .leading) {
                            Text("Systemdiagnose")
                                .font(.headline)
                            Text("Prüft Kernel, Journal, Audit-Chain, Pfade und Sync")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            // Der Knopf
            Section {
                Button {
                    runDiagnostic()
                } label: {
                    HStack {
                        if isRunning {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "play.fill")
                        }
                        Text(report == nil ? "Diagnose starten" : "Erneut prüfen")
                            .fontWeight(.medium)
                    }
                }
                .disabled(isRunning)
            }

            // Ergebnisse
            if let report {
                Section("Ergebnisse") {
                    ForEach(report.checks) { check in
                        HStack(spacing: 10) {
                            // Ampel
                            Circle()
                                .fill(colorForCheck(check))
                                .frame(width: 10, height: 10)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(check.name)
                                    .font(.subheadline)

                                Text(check.details)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(3)
                            }

                            Spacer()

                            Text(check.severity.rawValue)
                                .font(.caption2)
                                .fontWeight(.bold)
                                .foregroundStyle(colorForCheck(check))
                        }
                    }
                }

                // Export
                Section {
                    Button {
                        showFullReport = true
                    } label: {
                        Label("Vollständigen Report anzeigen", systemImage: "doc.text")
                    }
                }
            }
        }
        .navigationTitle("Systemdiagnose")
        .sheet(isPresented: $showFullReport) {
            if let report {
                NavigationStack {
                    ScrollView {
                        Text(report.fullReport)
                            .font(.system(.caption, design: .monospaced))
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .navigationTitle("Diagnose-Report")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fertig") { showFullReport = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            ShareLink(item: report.fullReport)
                        }
                    }
                }
            }
        }
    }

    private func runDiagnostic() {
        isRunning = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = SystemDiagnostic.runFullDiagnostic()
            DispatchQueue.main.async {
                report = result
                isRunning = false
            }
        }
    }

    private func colorForCheck(_ check: DiagnosticCheck) -> Color {
        switch check.severity {
        case .ok:       return Color(red: 0.30, green: 0.69, blue: 0.31)
        case .warning:  return .orange
        case .critical: return Color(red: 0.91, green: 0.35, blue: 0.24)
        }
    }
}
