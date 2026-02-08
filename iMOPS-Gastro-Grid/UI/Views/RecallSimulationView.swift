//
//  RecallSimulationView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Rückruf-Simulation (A.5) — Views
//

import SwiftUI

// MARK: - Recall Simulation View

@available(iOS 17.0, *)
struct RecallSimulationView: View {
    @State private var store = RecallStore()
    @State private var showStartSheet = false

    var body: some View {
        List {
            // Status
            Section("Status") {
                if let last = store.simulations.first {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Letzte Übung: \(last.datum)")
                        if let dauer = last.dauerMinuten {
                            Text("Dauer: \(dauer) Minuten")
                                .font(.caption)
                        }
                        HStack {
                            if last.zielErreicht {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(.green)
                                Text("Ziel erreicht (< 4h)")
                            } else if last.abgeschlossen.isEmpty {
                                Image(systemName: "clock.fill")
                                    .foregroundColor(.orange)
                                Text("Läuft…")
                            } else {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.red)
                                Text("Ziel verfehlt (> 4h)")
                            }
                        }
                        .font(.caption)
                    }
                } else {
                    Text("Noch keine Simulation durchgeführt")
                        .foregroundColor(.secondary)
                }
            }

            // Neue Simulation
            Section {
                Button("Neue Simulation starten") { showStartSheet = true }
            }

            // Historie
            if !store.simulations.isEmpty {
                Section("Historie") {
                    ForEach(store.simulations) { sim in
                        NavigationLink(destination: RecallDetailView(store: store, simulationId: sim.id)) {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(sim.szenario)
                                        .lineLimit(1)
                                    Text(sim.datum)
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                if sim.abgeschlossen.isEmpty {
                                    Text("Offen")
                                        .font(.caption2)
                                        .foregroundColor(.orange)
                                } else {
                                    Image(systemName: sim.zielErreicht ? "checkmark" : "xmark")
                                        .foregroundColor(sim.zielErreicht ? .green : .red)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Rückruf-Simulation")
        .sheet(isPresented: $showStartSheet) {
            StartRecallSheet(store: store, isPresented: $showStartSheet)
        }
        .onAppear { store.refresh() }
    }
}

// MARK: - Recall Detail

@available(iOS 17.0, *)
struct RecallDetailView: View {
    let store: RecallStore
    let simulationId: String
    @State private var wareZurueck: Double = 100
    @State private var lessonsLearned = ""
    @State private var kundenIdent: String = "0"
    @State private var kundenKontakt: String = "0"

    private var sim: RecallData? {
        store.loadSimulation(id: simulationId)
    }

    var body: some View {
        List {
            if let s = sim {
                Section("Szenario") {
                    LabeledContent("Szenario", value: s.szenario)
                    LabeledContent("Produkt", value: s.produkt)
                    if !s.charge.isEmpty { LabeledContent("Charge", value: s.charge) }
                    LabeledContent("Leiter", value: s.leiter)
                }

                Section("Zeitnahme") {
                    LabeledContent("Start", value: s.start.isEmpty ? "–" : s.start)
                    LabeledContent("Identifiziert", value: s.identifiziert.isEmpty ? "–" : s.identifiziert)
                    LabeledContent("Kontaktiert", value: s.kontaktiert.isEmpty ? "–" : s.kontaktiert)
                    LabeledContent("Abgeschlossen", value: s.abgeschlossen.isEmpty ? "–" : s.abgeschlossen)
                }

                // Offene Schritte
                if s.abgeschlossen.isEmpty {
                    Section("Nächste Schritte") {
                        if s.identifiziert.isEmpty {
                            Button("Charge identifiziert") {
                                store.markIdentified(simulationId: simulationId)
                            }
                        }

                        if s.kontaktiert.isEmpty && !s.identifiziert.isEmpty {
                            TextField("Kunden identifiziert", text: $kundenIdent)
                                .keyboardType(.numberPad)
                            TextField("Kunden kontaktiert", text: $kundenKontakt)
                                .keyboardType(.numberPad)
                            Button("Kunden kontaktiert") {
                                store.markContacted(
                                    simulationId: simulationId,
                                    kundenIdentifiziert: Int(kundenIdent) ?? 0,
                                    kundenKontaktiert: Int(kundenKontakt) ?? 0
                                )
                            }
                        }

                        if !s.kontaktiert.isEmpty {
                            VStack(alignment: .leading) {
                                Text("Ware zurück: \(Int(wareZurueck))%")
                                Slider(value: $wareZurueck, in: 0...100, step: 5)
                            }
                            TextField("Lessons Learned", text: $lessonsLearned, axis: .vertical)
                                .lineLimit(2...4)
                            Button("Simulation abschließen") {
                                store.completeSimulation(
                                    simulationId: simulationId,
                                    wareZurueckProzent: wareZurueck,
                                    lessonsLearned: lessonsLearned
                                )
                            }
                            .tint(.green)
                        }
                    }
                }

                // Ergebnis
                if !s.abgeschlossen.isEmpty {
                    Section("Ergebnis") {
                        if let dauer = s.dauerMinuten {
                            LabeledContent("Dauer", value: "\(dauer) Minuten")
                        }
                        LabeledContent("Kunden identifiziert", value: "\(s.kundenIdentifiziert)")
                        LabeledContent("Kunden kontaktiert", value: "\(s.kundenKontaktiert)")
                        LabeledContent("Ware zurück", value: "\(Int(s.wareZurueckProzent))%")
                        HStack {
                            Text("4h-Ziel (IFS)")
                            Spacer()
                            if s.zielErreicht {
                                Text("Erreicht")
                                    .foregroundColor(.green)
                            } else {
                                Text("Verfehlt")
                                    .foregroundColor(.red)
                            }
                        }
                    }
                }

                if !s.lessonsLearned.isEmpty {
                    Section("Lessons Learned") {
                        Text(s.lessonsLearned)
                    }
                }
            }
        }
        .navigationTitle("Simulation Details")
    }
}

// MARK: - Start Recall Sheet

@available(iOS 17.0, *)
struct StartRecallSheet: View {
    let store: RecallStore
    @Binding var isPresented: Bool

    @State private var szenario = ""
    @State private var produkt = ""
    @State private var charge = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Szenario") {
                    TextField("Szenario (z.B. Salmonellen in Charge X)", text: $szenario, axis: .vertical)
                        .lineLimit(2...3)
                    TextField("Betroffenes Produkt", text: $produkt)
                    TextField("Chargennummer (optional)", text: $charge)
                }
            }
            .navigationTitle("Neue Simulation")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Starten") {
                        _ = store.startSimulation(szenario: szenario, produkt: produkt, charge: charge)
                        isPresented = false
                    }
                    .disabled(szenario.isEmpty || produkt.isEmpty)
                }
            }
        }
    }
}
