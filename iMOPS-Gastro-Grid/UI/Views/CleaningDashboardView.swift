//
//  CleaningDashboardView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4 A.1: Reinigung & Desinfektion Dashboard.
//  Übersicht über fällige Reinigungen, letzte Durchführungen, Erfassung neuer Reinigungen.
//

import SwiftUI
import SwiftData

@available(iOS 17.0, *)
struct CleaningDashboardView: View {
    @Query(sort: \CleaningSchedule.area) var schedules: [CleaningSchedule]
    @Query(sort: \CleaningRecord.date, order: .reverse) var recentRecords: [CleaningRecord]
    @Environment(\.modelContext) private var modelContext

    @State private var showAddSheet = false

    var dueToday: [CleaningSchedule] {
        schedules.filter { $0.isActive && $0.isDueToday }
    }

    var body: some View {
        List {
            // Heute fällig
            Section {
                if dueToday.isEmpty {
                    Text("Keine Reinigungen heute fällig")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(dueToday) { schedule in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(schedule.area)
                                    .font(.headline)
                                Text(schedule.frequency.capitalized)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let assignee = schedule.assignedTo {
                                Text(assignee)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } header: {
                Text("Heute f\u{00E4}llig (\(dueToday.count))")
            }

            // Letzte Reinigungen
            Section {
                if recentRecords.isEmpty {
                    Text("Noch keine Reinigungen erfasst")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(recentRecords.prefix(10)) { record in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(record.area)
                                    .font(.subheadline)
                                Text(record.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if record.verified {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundStyle(.green)
                            } else {
                                Text("Offen")
                                    .font(.caption2)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.2))
                                    .cornerRadius(4)
                            }
                        }
                    }
                }
            } header: {
                Text("Letzte Reinigungen")
            }

            // Alle Pläne
            Section {
                ForEach(schedules.filter { $0.isActive }) { schedule in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(schedule.area)
                            HStack(spacing: 4) {
                                Text(schedule.frequency.capitalized)
                                if let sop = schedule.sopReference {
                                    Text("| \(sop)")
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("N\u{00E4}chster: \(schedule.nextDue.formatted(date: .abbreviated, time: .omitted))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Reinigungspl\u{00E4}ne")
            }
        }
        .navigationTitle("Reinigung")
        .toolbar {
            Button {
                showAddSheet = true
            } label: {
                Label("Reinigung", systemImage: "plus")
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddCleaningRecordView()
        }
    }
}

// MARK: - Add Cleaning Record Sheet

@available(iOS 17.0, *)
struct AddCleaningRecordView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var area = ""
    @State private var method = "Wischen"
    @State private var chemicals = ""
    @State private var notes = ""

    private let methods = ["Wischen", "Desinfektion", "Grundreinigung", "Dampfreinigung"]
    private let areas = ["K\u{00FC}che", "K\u{00FC}hlraum", "Lager", "Personalraum", "Umkleide", "Toiletten", "Eingang"]

    var body: some View {
        NavigationStack {
            Form {
                Picker("Bereich", selection: $area) {
                    Text("Bitte w\u{00E4}hlen").tag("")
                    ForEach(areas, id: \.self) { a in
                        Text(a).tag(a)
                    }
                }

                Picker("Methode", selection: $method) {
                    ForEach(methods, id: \.self) { m in
                        Text(m).tag(m)
                    }
                }

                TextField("Verwendete Mittel", text: $chemicals)
                TextField("Anmerkungen", text: $notes, axis: .vertical)
                    .lineLimit(3)
            }
            .navigationTitle("Neue Reinigung")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        saveRecord()
                    }
                    .disabled(area.isEmpty)
                }
            }
        }
    }

    private func saveRecord() {
        let record = CleaningRecord(
            area: area,
            performedBy: "SYSTEM",
            method: method,
            chemicals: chemicals.isEmpty ? nil : chemicals,
            sopReference: "SOP-CLEAN-01"
        )
        record.notes = notes.isEmpty ? nil : notes
        modelContext.insert(record)
        try? modelContext.save()

        // Audit
        TheBrain.shared.auditTrail?.log(
            action: "CLEANING_RECORDED",
            userId: "SYSTEM",
            details: "Reinigung: \(area) (\(method))",
            actorType: .system,
            objectType: "CleaningRecord",
            objectId: record.id.uuidString,
            result: .ok,
            sopId: "SOP-CLEAN-01"
        )

        dismiss()
    }
}
