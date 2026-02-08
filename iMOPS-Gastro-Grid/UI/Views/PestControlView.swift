//
//  PestControlView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Schädlingsbekämpfung (A.2) — Views
//

import SwiftUI

// MARK: - Pest Control Map View

@available(iOS 17.0, *)
struct PestControlMapView: View {
    @State private var store = PestControlStore()
    @State private var showAddStation = false
    @State private var showCheckSheet = false
    @State private var selectedStation: PestStationData?

    var body: some View {
        List {
            // Fällige Kontrollen
            if !store.dueStations.isEmpty {
                Section("Kontrolle fällig (\(store.dueStations.count))") {
                    ForEach(store.dueStations) { station in
                        PestStationRow(station: station)
                            .onTapGesture {
                                selectedStation = station
                                showCheckSheet = true
                            }
                    }
                }
            }

            // Alle Stationen
            Section("Alle Stationen (\(store.stations.count))") {
                if store.stations.isEmpty {
                    Text("Noch keine Köderstationen angelegt")
                        .foregroundColor(.secondary)
                }
                ForEach(store.stations) { station in
                    PestStationRow(station: station)
                        .onTapGesture {
                            selectedStation = station
                            showCheckSheet = true
                        }
                }
            }

            // Letzte Kontrollen
            if !store.recentChecks.isEmpty {
                Section("Letzte Kontrollen") {
                    ForEach(store.recentChecks.prefix(10)) { check in
                        HStack {
                            Text(check.datum)
                                .font(.caption.monospaced())
                            Text(check.befund)
                            Spacer()
                            if check.gemeldet {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.red)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Köderstationen")
        .toolbar {
            Button("+ Station") { showAddStation = true }
        }
        .sheet(isPresented: $showAddStation) {
            AddPestStationSheet(store: store, isPresented: $showAddStation)
        }
        .sheet(isPresented: $showCheckSheet) {
            if let station = selectedStation {
                RecordPestCheckSheet(store: store, station: station, isPresented: $showCheckSheet)
            }
        }
        .onAppear { store.refresh() }
    }
}

// MARK: - Station Row

struct PestStationRow: View {
    let station: PestStationData

    var body: some View {
        HStack {
            Text(station.nr)
                .font(.headline.monospaced())

            VStack(alignment: .leading) {
                Text(station.ort)
                Text(station.typ)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if station.istFaellig {
                Text("Fällig")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.orange)
                    .foregroundColor(.white)
                    .cornerRadius(4)
            } else {
                Text("OK")
                    .font(.caption2.bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(4)
            }
        }
    }
}

// MARK: - Add Station Sheet

@available(iOS 17.0, *)
struct AddPestStationSheet: View {
    let store: PestControlStore
    @Binding var isPresented: Bool

    @State private var nr = ""
    @State private var ort = ""
    @State private var typ = "Köderbox"
    @State private var intervall: Double = 30

    private let typen = ["Köderbox", "Falle", "UV-Lampe", "Pheromonfalle"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Station") {
                    TextField("Nummer (z.B. K01)", text: $nr)
                    TextField("Standort", text: $ort)
                    Picker("Typ", selection: $typ) {
                        ForEach(typen, id: \.self) { t in Text(t).tag(t) }
                    }
                }

                Section("Kontrollintervall") {
                    VStack(alignment: .leading) {
                        Text("Alle \(Int(intervall)) Tage")
                        Slider(value: $intervall, in: 7...90, step: 7)
                    }
                }
            }
            .navigationTitle("Neue Station")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        store.addStation(nr: nr, ort: ort, typ: typ, intervall: Int(intervall))
                        isPresented = false
                    }
                    .disabled(nr.isEmpty || ort.isEmpty)
                }
            }
        }
    }
}

// MARK: - Record Check Sheet

@available(iOS 17.0, *)
struct RecordPestCheckSheet: View {
    let store: PestControlStore
    let station: PestStationData
    @Binding var isPresented: Bool

    @State private var befund = "Keine"
    @State private var massnahme = ""
    @State private var gemeldet = false
    @State private var notizen = ""

    private let befunde = ["Keine", "Köder angenommen", "Spuren", "Befall"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Station \(station.nr) — \(station.ort)") {
                    Picker("Befund", selection: $befund) {
                        ForEach(befunde, id: \.self) { b in Text(b).tag(b) }
                    }
                }

                if befund != "Keine" {
                    Section("Bei Fund") {
                        TextField("Maßnahme", text: $massnahme, axis: .vertical)
                            .lineLimit(2...4)
                        Toggle("Schädlingsbekämpfer gemeldet", isOn: $gemeldet)
                    }
                }

                Section("Notizen") {
                    TextField("Notizen", text: $notizen, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Kontrolle")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        store.recordCheck(
                            stationId: station.id,
                            befund: befund,
                            massnahme: massnahme,
                            gemeldet: gemeldet,
                            notizen: notizen
                        )
                        isPresented = false
                    }
                }
            }
        }
    }
}
