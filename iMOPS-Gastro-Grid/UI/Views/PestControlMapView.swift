//
//  PestControlMapView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4 A.2: Schädlingsbekämpfung Übersicht.
//  Liste aller Köderstationen mit Fälligkeits-Status und Kontroll-Erfassung.
//

import SwiftUI
import SwiftData

@available(iOS 17.0, *)
struct PestControlMapView: View {
    @Query(sort: \PestControlStation.stationNumber) var stations: [PestControlStation]
    @Environment(\.modelContext) private var modelContext

    @State private var showAddStation = false

    var dueStations: [PestControlStation] {
        stations.filter { $0.isActive && $0.isDue }
    }

    var body: some View {
        List {
            // Status-Übersicht
            Section {
                HStack {
                    VStack(alignment: .leading) {
                        Text("\(stations.filter { $0.isActive }.count)")
                            .font(.title.bold())
                        Text("Aktive Stationen")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("\(dueStations.count)")
                            .font(.title.bold())
                            .foregroundStyle(dueStations.isEmpty ? .green : .orange)
                        Text("F\u{00E4}llig")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Stationen
            Section {
                ForEach(stations.filter { $0.isActive }) { station in
                    HStack {
                        Text(station.stationNumber)
                            .font(.headline.monospaced())
                            .frame(width: 40)

                        VStack(alignment: .leading) {
                            Text(station.location)
                            Text(station.type)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if station.isDue {
                            Text("F\u{00E4}llig")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.orange)
                                .foregroundStyle(.white)
                                .cornerRadius(4)
                        } else {
                            Text("OK")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.green)
                                .foregroundStyle(.white)
                                .cornerRadius(4)
                        }
                    }
                }
            } header: {
                Text("K\u{00F6}derstationen")
            }
        }
        .navigationTitle("Sch\u{00E4}dlingskontrolle")
        .toolbar {
            Button {
                showAddStation = true
            } label: {
                Label("Station", systemImage: "plus")
            }
        }
        .sheet(isPresented: $showAddStation) {
            AddPestControlCheckView(stations: stations.filter { $0.isActive })
        }
    }
}

// MARK: - Add Check Sheet

@available(iOS 17.0, *)
struct AddPestControlCheckView: View {
    let stations: [PestControlStation]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var selectedStationId: UUID?
    @State private var findings = "Keine"
    @State private var action = ""
    @State private var notes = ""

    private let findingsOptions = ["Keine", "K\u{00F6}der angenommen", "Befall", "Station besch\u{00E4}digt"]

    var body: some View {
        NavigationStack {
            Form {
                Picker("Station", selection: $selectedStationId) {
                    Text("Bitte w\u{00E4}hlen").tag(Optional<UUID>.none)
                    ForEach(stations) { station in
                        Text("\(station.stationNumber) – \(station.location)").tag(Optional(station.id))
                    }
                }

                Picker("Befund", selection: $findings) {
                    ForEach(findingsOptions, id: \.self) { f in
                        Text(f).tag(f)
                    }
                }

                if findings != "Keine" {
                    TextField("Ma\u{00DF}nahme", text: $action)
                }

                TextField("Anmerkungen", text: $notes, axis: .vertical)
                    .lineLimit(3)
            }
            .navigationTitle("Kontrolle erfassen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { saveCheck() }
                        .disabled(selectedStationId == nil)
                }
            }
        }
    }

    private func saveCheck() {
        guard let stationId = selectedStationId else { return }
        let check = PestControlCheck(stationId: stationId, checkedBy: "SYSTEM", findings: findings)
        check.action = action.isEmpty ? nil : action
        check.notes = notes.isEmpty ? nil : notes
        check.reported = findings != "Keine"
        modelContext.insert(check)

        // Update station lastChecked
        if let station = stations.first(where: { $0.id == stationId }) {
            station.lastChecked = Date()
        }

        try? modelContext.save()

        // Audit
        TheBrain.shared.auditTrail?.log(
            action: "PEST_CONTROL_CHECK",
            userId: "SYSTEM",
            details: "Station \(selectedStationId?.uuidString.prefix(8) ?? "?") – Befund: \(findings)",
            actorType: .system,
            objectType: "PestControlCheck",
            objectId: check.id.uuidString,
            result: findings == "Keine" ? .ok : .fail
        )

        dismiss()
    }
}
