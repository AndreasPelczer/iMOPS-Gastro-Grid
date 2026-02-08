//
//  QuickActionFAB.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4 Backlog: Primary Action FAB
//  Floating Action Button für Schnellzugriff (1 Tap):
//  - Temperatur erfassen (CCP)
//  - Reinigung bestätigen
//

import SwiftUI

// MARK: - FAB Overlay

@available(iOS 17.0, *)
struct QuickActionFAB: View {
    @State private var expanded = false
    @State private var showTempSheet = false
    @State private var showCleanSheet = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            Spacer()

            if expanded {
                // Reinigung
                QuickActionItem(
                    label: "Reinigung",
                    icon: "sparkles",
                    color: .blue
                ) {
                    expanded = false
                    showCleanSheet = true
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))

                // Temperatur
                QuickActionItem(
                    label: "Temperatur",
                    icon: "thermometer.medium",
                    color: .orange
                ) {
                    expanded = false
                    showTempSheet = true
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Main FAB
            Button {
                withAnimation(.spring(response: 0.3)) {
                    expanded.toggle()
                }
            } label: {
                Image(systemName: expanded ? "xmark" : "plus")
                    .font(.title2.bold())
                    .foregroundColor(.white)
                    .frame(width: 56, height: 56)
                    .background(expanded ? Color.secondary : Color.accentColor)
                    .clipShape(Circle())
                    .shadow(radius: 4)
            }
        }
        .padding(.trailing, 20)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .sheet(isPresented: $showTempSheet) {
            QuickTemperatureSheet(isPresented: $showTempSheet)
        }
        .sheet(isPresented: $showCleanSheet) {
            QuickCleaningSheet(isPresented: $showCleanSheet)
        }
    }
}

// MARK: - Quick Action Item

struct QuickActionItem: View {
    let label: String
    let icon: String
    let color: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(label)
                    .font(.subheadline.bold())
                    .foregroundColor(.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(UIColor.secondarySystemBackground))
                    .cornerRadius(8)

                Image(systemName: icon)
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(color)
                    .clipShape(Circle())
                    .shadow(radius: 2)
            }
        }
    }
}

// MARK: - Quick Temperature Sheet

@available(iOS 17.0, *)
struct QuickTemperatureSheet: View {
    @Binding var isPresented: Bool
    @State private var store = TemperatureStore()

    @State private var ort = ""
    @State private var typ = "kuehlung"
    @State private var wert: Double = 4.0
    @State private var massnahme = ""

    private let orte = ["Kühlraum 1", "Kühlraum 2", "Tiefkühler", "Theke",
                        "Wareneingang", "Ausgabe"]

    private var grenzwert: Double {
        typ == "kern" ? 72.0 : 7.0
    }

    private var istOk: Bool {
        if typ == "kern" { return wert >= grenzwert }
        return wert <= grenzwert
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Ort", selection: $ort) {
                        Text("Auswählen…").tag("")
                        ForEach(orte, id: \.self) { o in Text(o).tag(o) }
                    }

                    Picker("Typ", selection: $typ) {
                        Text("Kühlung (max \(String(format: "%.0f", 7.0))°C)").tag("kuehlung")
                        Text("Kerntemperatur (min \(String(format: "%.0f", 72.0))°C)").tag("kern")
                    }
                }

                Section {
                    VStack(alignment: .center, spacing: 8) {
                        Text("\(String(format: "%.1f", wert))°C")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .foregroundColor(istOk ? .green : .red)

                        Slider(value: $wert,
                               in: typ == "kern" ? 40...100 : -25...15,
                               step: 0.5)

                        Text(istOk ? "Im Grenzwert" : "ABWEICHUNG!")
                            .font(.caption.bold())
                            .foregroundColor(istOk ? .green : .red)
                    }
                    .padding(.vertical, 8)
                }

                if !istOk {
                    Section("Korrekturmaßnahme (Pflicht bei Abweichung)") {
                        TextField("Maßnahme", text: $massnahme, axis: .vertical)
                            .lineLimit(2...4)
                    }
                }

                // Heutige Messungen
                if !store.todayReadings.isEmpty {
                    Section("Heute (\(store.todayReadings.count))") {
                        ForEach(store.todayReadings.prefix(5)) { r in
                            HStack {
                                Text(r.ort)
                                    .font(.caption)
                                Spacer()
                                Text("\(String(format: "%.1f", r.wert))°C")
                                    .font(.caption.monospaced())
                                Image(systemName: r.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundColor(r.ok ? .green : .red)
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Temperatur")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        store.recordTemperature(
                            ort: ort,
                            typ: typ,
                            wert: wert,
                            massnahme: massnahme
                        )
                        isPresented = false
                    }
                    .disabled(ort.isEmpty || (!istOk && massnahme.isEmpty))
                }
            }
            .onAppear { store.refresh() }
        }
    }
}

// MARK: - Quick Cleaning Sheet

@available(iOS 17.0, *)
struct QuickCleaningSheet: View {
    @Binding var isPresented: Bool
    @State private var store = CleaningStore()

    @State private var bereich = ""
    @State private var methode = "Wischen"

    private let bereiche = ["Küche", "Kühlraum", "Lager", "Spülküche", "Personalraum",
                            "Toiletten", "Gastraum", "Theke", "Ausgabe"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Bereich", selection: $bereich) {
                        Text("Auswählen…").tag("")
                        ForEach(bereiche, id: \.self) { b in Text(b).tag(b) }
                    }
                    Picker("Methode", selection: $methode) {
                        Text("Wischen").tag("Wischen")
                        Text("Desinfektion").tag("Desinfektion")
                        Text("Grundreinigung").tag("Grundreinigung")
                    }
                }

                // Heute fällig
                if !store.dueToday.isEmpty {
                    Section("Noch fällig heute") {
                        ForEach(store.dueToday) { s in
                            Button(s.bereich) {
                                bereich = s.bereich
                            }
                        }
                    }
                }
            }
            .navigationTitle("Reinigung")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Erledigt") {
                        store.recordCleaning(bereich: bereich, methode: methode)
                        isPresented = false
                    }
                    .disabled(bereich.isEmpty)
                }
            }
            .onAppear { store.refresh() }
        }
    }
}
