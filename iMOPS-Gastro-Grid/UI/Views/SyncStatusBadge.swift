//
//  SyncStatusBadge.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: Kompakter Sync-Status für die UI.
//
//  Zeigt dem Koch auf einen Blick:
//  - Grün: Synchronisiert
//  - Orange: Events pending (Zahl)
//  - Rot: Fehler
//  - Grau: Offline
//
//  Einfügen: SyncStatusBadge(engine: syncEngine, network: networkMonitor)
//

import SwiftUI

@available(iOS 17.0, *)
struct SyncStatusBadge: View {
    let engine: SyncEngine
    let network: NetworkMonitor

    var body: some View {
        HStack(spacing: 6) {
            // Status-Punkt
            Circle()
                .fill(statusColor)
                .frame(width: 8, height: 8)

            // Status-Text
            Text(statusText)
                .font(.caption2)
                .foregroundStyle(.secondary)

            // Pending-Count Badge
            if engine.pendingPushCount > 0 {
                Text("\(engine.pendingPushCount)")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Color.orange)
                    .clipShape(Capsule())
            }
        }
    }

    private var statusColor: Color {
        if !network.isConnected { return .gray }

        switch engine.status {
        case .idle:
            return engine.pendingPushCount > 0
                ? .orange
                : Color(red: 0.30, green: 0.69, blue: 0.31)
        case .pushing, .pulling, .merging:
            return .blue
        case .error:
            return .red
        case .offline:
            return .gray
        case .disabled:
            return .gray
        }
    }

    private var statusText: String {
        if !network.isConnected { return "Offline" }

        switch engine.status {
        case .idle:
            if engine.pendingPushCount > 0 {
                return "\(engine.pendingPushCount) pending"
            }
            return "Sync OK"
        case .pushing:    return "Sende..."
        case .pulling:    return "Empfange..."
        case .merging:    return "Merge..."
        case .error:      return "Sync-Fehler"
        case .offline:    return "Offline"
        case .disabled:   return "Sync aus"
        }
    }
}
