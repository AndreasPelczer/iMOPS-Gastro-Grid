//
//  CleaningDashboardView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Reinigung & Desinfektion (A.1) — Views
//

import SwiftUI

// MARK: - Cleaning Dashboard

@available(iOS 17.0, *)
struct CleaningDashboardView: View {
    @State private var store = CleaningStore()
    @State private var showRecordSheet = false
    @State private var showScheduleSheet = false

    var body: some View {
        List {
            // Heute fällig
            Section {
                if store.dueToday.isEmpty {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                        Text("Alle Reinigungen erledigt")
                    }
                } else {
                    ForEach(store.dueToday) { schedule in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(schedule.bereich)
                                    .font(.headline)
                                Text(schedule.frequenz.capitalized)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text("Fällig")
                                .font(.caption2.bold())
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange)
                                .foregroundColor(.white)
                                .cornerRadius(4)
                        }
                    }
                }
            } header: {
                Text("Heute fällig (\(store.dueToday.count))")
            }

            // Heute erledigt (mit 4-Augen-Status)
            if !store.todayRecords.isEmpty {
                Section("Heute erledigt") {
                    ForEach(store.todayRecords) { record in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(record.bereich)
                                    .font(.headline)
                                Text("von: \(record.von)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }

                            Spacer()

                            if record.geprueft {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundColor(.green)
                            } else {
                                Button("Prüfen") {
                                    store.verifyCleaning(datum: record.datum, bereich: record.bereich)
                                }
                                .buttonStyle(.bordered)
                                .tint(.blue)
                            }
                        }
                    }
                }
            }

            // Aktionen
            Section {
                Button("Reinigung dokumentieren") { showRecordSheet = true }
                Button("Reinigungsplan verwalten") { showScheduleSheet = true }
            }

            // Letzte Reinigungen
            if !store.recentRecords.isEmpty {
                Section("Letzte Reinigungen") {
                    ForEach(store.recentRecords.prefix(10)) { record in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(record.bereich)
                                Text("\(record.datum) — \(record.von)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if record.geprueft {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundColor(.green)
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Reinigung")
        .sheet(isPresented: $showRecordSheet) {
            RecordCleaningSheet(store: store, isPresented: $showRecordSheet)
        }
        .sheet(isPresented: $showScheduleSheet) {
            ManageScheduleSheet(store: store, isPresented: $showScheduleSheet)
        }
        .onAppear { store.refresh() }
    }
}

// MARK: - Record Cleaning Sheet

@available(iOS 17.0, *)
struct RecordCleaningSheet: View {
    let store: CleaningStore
    @Binding var isPresented: Bool

    @State private var bereich = ""
    @State private var methode = ""
    @State private var mittel = ""
    @State private var notizen = ""

    private let methoden = ["Wischen", "Desinfektion", "Grundreinigung", "Dampfreinigung"]
    private let bereiche = ["Küche", "Kühlraum", "Lager", "Spülküche", "Personalraum",
                            "Toiletten", "Gastraum", "Theke", "Ausgabe"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Bereich") {
                    Picker("Bereich", selection: $bereich) {
                        Text("Auswählen…").tag("")
                        ForEach(bereiche, id: \.self) { b in Text(b).tag(b) }
                    }
                }

                Section("Durchführung") {
                    Picker("Methode", selection: $methode) {
                        Text("Auswählen…").tag("")
                        ForEach(methoden, id: \.self) { m in Text(m).tag(m) }
                    }
                    TextField("Verwendete Mittel", text: $mittel)
                }

                Section("Notizen") {
                    TextField("Notizen", text: $notizen, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Reinigung erfassen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        store.recordCleaning(
                            bereich: bereich,
                            methode: methode,
                            mittel: mittel,
                            notizen: notizen
                        )
                        isPresented = false
                    }
                    .disabled(bereich.isEmpty)
                }
            }
        }
    }
}

// MARK: - Manage Schedule Sheet

@available(iOS 17.0, *)
struct ManageScheduleSheet: View {
    let store: CleaningStore
    @Binding var isPresented: Bool

    @State private var bereich = ""
    @State private var frequenz = "daily"

    private let bereiche = ["Küche", "Kühlraum", "Lager", "Spülküche", "Personalraum",
                            "Toiletten", "Gastraum", "Theke", "Ausgabe"]
    private let frequenzen = [("daily", "Täglich"), ("weekly", "Wöchentlich"), ("monthly", "Monatlich")]

    var body: some View {
        NavigationStack {
            Form {
                Section("Bestehende Pläne") {
                    if store.schedules.isEmpty {
                        Text("Noch keine Reinigungspläne")
                            .foregroundColor(.secondary)
                    }
                    ForEach(store.schedules) { s in
                        HStack {
                            Text(s.bereich)
                                .font(.headline)
                            Spacer()
                            Text(s.frequenz.capitalized)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Section("Neuer Plan") {
                    Picker("Bereich", selection: $bereich) {
                        Text("Auswählen…").tag("")
                        ForEach(bereiche, id: \.self) { b in Text(b).tag(b) }
                    }
                    Picker("Frequenz", selection: $frequenz) {
                        ForEach(frequenzen, id: \.0) { f in
                            Text(f.1).tag(f.0)
                        }
                    }

                    Button("Plan hinzufügen") {
                        store.addSchedule(bereich: bereich, frequenz: frequenz)
                        bereich = ""
                    }
                    .disabled(bereich.isEmpty)
                }
            }
            .navigationTitle("Reinigungspläne")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { isPresented = false }
                }
            }
        }
    }
}
