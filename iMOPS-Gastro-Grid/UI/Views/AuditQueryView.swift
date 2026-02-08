//
//  AuditQueryView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 6.6: Audit-Abfrage
//  "Wer hatte wann Zugriff? Warum? Was wurde geblockt?"
//  Filtert AuditLogEntry nach Zeitraum, Aktion, Ergebnis.
//

import SwiftUI

@available(iOS 17.0, *)
struct AuditQueryView: View {
    let brain = TheBrain.shared

    @State private var entries: [AuditLogEntry] = []
    @State private var filterDate = Date()
    @State private var filterAction = "ALLE"
    @State private var filterResult = "ALLE"
    @State private var isLoading = false

    private let actionFilters = ["ALLE", "ROLE_CHANGE", "ROLE_CHANGE_DENIED", "PIN_SET",
                                  "SET", "KILL", "EXPORT", "SAVE_DENIED", "INTEGRITY_CHECK"]
    private let resultFilters = ["ALLE", "OK", "DENIED"]

    var body: some View {
        List {
            // Filter Section
            Section("Filter") {
                DatePicker("Datum", selection: $filterDate, displayedComponents: .date)

                Picker("Aktion", selection: $filterAction) {
                    ForEach(actionFilters, id: \.self) { action in
                        Text(action).tag(action)
                    }
                }

                Picker("Ergebnis", selection: $filterResult) {
                    ForEach(resultFilters, id: \.self) { result in
                        Text(result).tag(result)
                    }
                }

                Button("Suchen") {
                    loadEntries()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.30, green: 0.69, blue: 0.31))
            }

            // Stats
            Section("Ergebnis: \(filteredEntries.count) Einträge") {
                if !filteredEntries.isEmpty {
                    let denied = filteredEntries.filter { $0.result == "DENIED" }.count
                    let roles = Set(filteredEntries.compactMap { $0.role }).sorted()

                    LabeledContent("Erlaubt") {
                        Text("\(filteredEntries.count - denied)")
                            .foregroundStyle(Color(red: 0.30, green: 0.69, blue: 0.31))
                    }

                    LabeledContent("Geblockt") {
                        Text("\(denied)")
                            .foregroundStyle(denied > 0
                                ? Color(red: 0.91, green: 0.35, blue: 0.24)
                                : .secondary)
                    }

                    if !roles.isEmpty {
                        LabeledContent("Rollen aktiv") {
                            Text(roles.joined(separator: ", "))
                                .font(.caption)
                        }
                    }

                    LabeledContent("Policy") {
                        Text(filteredEntries.first?.policyVersion ?? "–")
                            .font(.caption.monospaced())
                    }
                }
            }

            // Entries
            Section("Einträge") {
                if filteredEntries.isEmpty {
                    ContentUnavailableView(
                        "Keine Einträge",
                        systemImage: "doc.text.magnifyingglass",
                        description: Text("Für diesen Tag und Filter gibt es keine Audit-Einträge.")
                    )
                } else {
                    ForEach(filteredEntries, id: \.id) { entry in
                        AuditQueryRow(entry: entry)
                    }
                }
            }
        }
        .navigationTitle("Audit-Abfrage")
        .onAppear {
            loadEntries()
        }
    }

    // MARK: - Data

    private var filteredEntries: [AuditLogEntry] {
        entries.filter { entry in
            let actionMatch = filterAction == "ALLE" || entry.action == filterAction
            let resultMatch = filterResult == "ALLE" || entry.result == filterResult
            return actionMatch && resultMatch
        }
    }

    private func loadEntries() {
        guard let trail = brain.auditTrail else { return }
        entries = trail.fetchEntries(for: filterDate)
    }
}

// MARK: - Row

@available(iOS 17.0, *)
private struct AuditQueryRow: View {
    let entry: AuditLogEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Top: Action + Result
            HStack {
                Text(entry.action)
                    .font(.subheadline.bold())

                Spacer()

                if let result = entry.result {
                    Text(result)
                        .font(.caption.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(result == "OK"
                                ? Color(red: 0.30, green: 0.69, blue: 0.31).opacity(0.15)
                                : Color(red: 0.91, green: 0.35, blue: 0.24).opacity(0.15))
                        )
                        .foregroundStyle(result == "OK"
                            ? Color(red: 0.30, green: 0.69, blue: 0.31)
                            : Color(red: 0.91, green: 0.35, blue: 0.24))
                }
            }

            // Middle: Details
            if let details = entry.details, !details.isEmpty {
                Text(details)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Bottom: Meta
            HStack(spacing: 8) {
                // Zeit
                Text(entry.timestamp, style: .time)
                    .font(.caption2.monospaced())

                // Rolle
                if let role = entry.role {
                    Text(role)
                        .font(.caption2)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.gray.opacity(0.1))
                        .clipShape(Capsule())
                }

                // Device (shortened)
                Text(String(entry.deviceId.prefix(8)))
                    .font(.caption2.monospaced())
                    .foregroundStyle(.tertiary)

                Spacer()

                // Policy
                if let pv = entry.policyVersion {
                    Text(pv)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.tertiary)
                }

                // Offline Flag
                if entry.isOffline == "true" {
                    Image(systemName: "wifi.slash")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
