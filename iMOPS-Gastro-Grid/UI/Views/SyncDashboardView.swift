//
//  SyncDashboardView.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: Detaillierte Sync-Übersicht.
//
//  Zeigt:
//  - Aktueller Sync-Status
//  - Netzwerk-Verbindung
//  - Letzter Sync-Zeitpunkt
//  - Push/Pull-Statistik
//  - Erkannte Konflikte
//  - Audit-Chain-Status pro Gerät
//  - Manueller Sync-Button
//

import SwiftUI

@available(iOS 17.0, *)
struct SyncDashboardView: View {
    let engine: SyncEngine
    let network: NetworkMonitor

    @State private var showAuditReport = false
    @State private var auditReport: String = ""

    var body: some View {
        Form {
            // Status-Übersicht
            Section("Sync-Status") {
                HStack {
                    Label("Status", systemImage: statusIcon)
                    Spacer()
                    SyncStatusBadge(engine: engine, network: network)
                }

                HStack {
                    Label("Netzwerk", systemImage: network.isConnected ? "wifi" : "wifi.slash")
                    Spacer()
                    Text(network.isConnected ? network.connectionType.uppercased() : "Offline")
                        .font(.caption)
                        .foregroundStyle(network.isConnected ? Color.primary : Color.red)
                }

                if let report = engine.lastReport {
                    HStack {
                        Label("Letzter Sync", systemImage: "clock")
                        Spacer()
                        Text(report.timestamp, style: .relative)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Statistik
            if let report = engine.lastReport {
                Section("Letzter Zyklus") {
                    HStack {
                        Label("Gesendet", systemImage: "arrow.up.circle")
                        Spacer()
                        Text("\(report.pushedCount) Events")
                            .font(.caption)
                    }

                    HStack {
                        Label("Empfangen", systemImage: "arrow.down.circle")
                        Spacer()
                        Text("\(report.pulledCount) Events")
                            .font(.caption)
                    }

                    if report.conflictCount > 0 {
                        HStack {
                            Label("Konflikte", systemImage: "exclamationmark.triangle")
                                .foregroundStyle(.orange)
                            Spacer()
                            Text("\(report.conflictCount) aufgelöst")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }

                    if let error = report.errorMessage {
                        HStack {
                            Label("Fehler", systemImage: "xmark.circle")
                                .foregroundStyle(.red)
                            Spacer()
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .lineLimit(2)
                        }
                    }
                }
            }

            // Pending Events
            if engine.pendingPushCount > 0 {
                Section("Warteschlange") {
                    HStack {
                        Label("\(engine.pendingPushCount) Events warten auf Sync", systemImage: "tray.full")
                            .foregroundStyle(.orange)
                    }

                    Text("Diese Events werden beim nächsten Sync-Zyklus gesendet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // Aktionen
            Section("Aktionen") {
                Button {
                    engine.sync()
                } label: {
                    Label("Jetzt synchronisieren", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(!network.isConnected)

                Button {
                    engine.refreshPendingCount()
                } label: {
                    Label("Status aktualisieren", systemImage: "arrow.clockwise")
                }
            }

            // Info
            Section {
                Text("Multi-Device Sync synchronisiert alle Kernel-Events über iCloud. Jedes Gerät behält seine lokale Kopie — bei Verbindungsverlust arbeitet die App normal weiter.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Multi-Device Sync")
    }

    private var statusIcon: String {
        switch engine.status {
        case .idle:     return "checkmark.circle"
        case .pushing:  return "arrow.up.circle"
        case .pulling:  return "arrow.down.circle"
        case .merging:  return "arrow.triangle.merge"
        case .error:    return "exclamationmark.triangle"
        case .offline:  return "wifi.slash"
        case .disabled: return "pause.circle"
        }
    }
}
