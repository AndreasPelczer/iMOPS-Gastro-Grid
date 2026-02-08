//
//  FoodFraudView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Food Fraud Bewertung (B.2) — Views
//

import SwiftUI

// MARK: - Food Fraud List

@available(iOS 17.0, *)
struct FoodFraudListView: View {
    @State private var store = FoodFraudStore()
    @State private var supplierStore = SupplierStore()
    @State private var showAddSheet = false

    var body: some View {
        List {
            if store.assessments.isEmpty {
                Text("Noch keine Food-Fraud-Bewertungen")
                    .foregroundColor(.secondary)
            }

            ForEach(store.assessments) { assessment in
                HStack {
                    VStack(alignment: .leading) {
                        Text(assessment.lieferantName)
                            .font(.headline)
                        Text(assessment.datum)
                            .font(.caption.monospaced())
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    VStack(alignment: .trailing) {
                        Text("\(assessment.risikoGesamt)/25")
                            .font(.caption.monospaced())
                        FraudRiskBadge(level: assessment.risikoLevel)
                    }
                }
            }
        }
        .navigationTitle("Food Fraud")
        .toolbar {
            Button("+ Bewertung") { showAddSheet = true }
        }
        .sheet(isPresented: $showAddSheet) {
            AddFoodFraudSheet(
                store: store,
                supplierStore: supplierStore,
                isPresented: $showAddSheet
            )
        }
        .onAppear {
            store.refresh()
            supplierStore.refresh()
        }
    }
}

// MARK: - Risk Badge

struct FraudRiskBadge: View {
    let level: String

    var body: some View {
        Text(level)
            .font(.caption2.bold())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(backgroundColor)
            .foregroundColor(.white)
            .cornerRadius(4)
    }

    var backgroundColor: Color {
        switch level {
        case "Niedrig": return .green
        case "Mittel": return .orange
        case "Hoch": return .red
        default: return Color(red: 0.5, green: 0, blue: 0) // Kritisch = Dunkelrot
        }
    }
}

// MARK: - Add Food Fraud Sheet

@available(iOS 17.0, *)
struct AddFoodFraudSheet: View {
    let store: FoodFraudStore
    let supplierStore: SupplierStore
    @Binding var isPresented: Bool

    @State private var selectedSupplierId = ""
    @State private var wirtschaftsdruck: Double = 1
    @State private var historisch: Double = 1
    @State private var lieferkette: Double = 1
    @State private var geografie: Double = 1
    @State private var preisanomalie: Double = 1
    @State private var massnahmen = ""
    @State private var notizen = ""

    private var risikoGesamt: Int {
        Int(wirtschaftsdruck) + Int(historisch) + Int(lieferkette) + Int(geografie) + Int(preisanomalie)
    }

    private var risikoLevel: String {
        switch risikoGesamt {
        case 0..<10: return "Niedrig"
        case 10..<15: return "Mittel"
        case 15..<20: return "Hoch"
        default: return "Kritisch"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Lieferant") {
                    Picker("Lieferant", selection: $selectedSupplierId) {
                        Text("Auswählen…").tag("")
                        ForEach(supplierStore.suppliers.filter { $0.aktiv }) { s in
                            Text(s.name).tag(s.id)
                        }
                    }
                }

                Section("Risikofaktoren (1–5)") {
                    RiskSlider(label: "Wirtschaftlicher Druck", value: $wirtschaftsdruck)
                    RiskSlider(label: "Historischer Betrug (Branche)", value: $historisch)
                    RiskSlider(label: "Lieferketten-Komplexität", value: $lieferkette)
                    RiskSlider(label: "Geografisches Risiko", value: $geografie)
                    RiskSlider(label: "Preisanomalie", value: $preisanomalie)
                }

                Section("Ergebnis") {
                    HStack {
                        Text("Risiko: \(risikoGesamt)/25")
                            .font(.headline)
                        Spacer()
                        FraudRiskBadge(level: risikoLevel)
                    }
                }

                Section("Maßnahmen") {
                    TextField("Gegenmaßnahmen", text: $massnahmen, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("Notizen") {
                    TextField("Notizen", text: $notizen, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Food Fraud Bewertung")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        store.addAssessment(
                            lieferantId: selectedSupplierId,
                            wirtschaftsdruck: Int(wirtschaftsdruck),
                            historisch: Int(historisch),
                            lieferkette: Int(lieferkette),
                            geografie: Int(geografie),
                            preisanomalie: Int(preisanomalie),
                            massnahmen: massnahmen,
                            notizen: notizen
                        )
                        isPresented = false
                    }
                    .disabled(selectedSupplierId.isEmpty)
                }
            }
        }
    }
}

// MARK: - Risk Slider

struct RiskSlider: View {
    let label: String
    @Binding var value: Double

    var body: some View {
        VStack(alignment: .leading) {
            Text("\(label): \(Int(value))")
            Slider(value: $value, in: 1...5, step: 1)
        }
    }
}
