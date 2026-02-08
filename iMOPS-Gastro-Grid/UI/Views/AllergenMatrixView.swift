//
//  AllergenMatrixView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Allergen-Matrix (A.4) — Views
//

import SwiftUI

// MARK: - Allergen Matrix View

@available(iOS 17.0, *)
struct AllergenMatrixView: View {
    @State private var store = AllergenStore()
    @State private var showAddSheet = false

    var body: some View {
        VStack(spacing: 0) {
            if store.rezepte.isEmpty {
                ContentUnavailableView {
                    Label("Keine Rezepte", systemImage: "fork.knife")
                } description: {
                    Text("Füge Rezepte hinzu um die Allergen-Matrix zu sehen.")
                }
            } else {
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 0) {
                        // Header
                        HStack(spacing: 0) {
                            Text("Gericht")
                                .frame(width: 140, alignment: .leading)
                                .font(.caption.bold())
                                .padding(.leading, 8)

                            ForEach(Allergen.allCases, id: \.self) { allergen in
                                Text(allergen.rawValue)
                                    .frame(width: 28)
                                    .font(.caption2.bold())
                            }
                        }
                        .padding(.vertical, 6)
                        .background(Color(UIColor.secondarySystemBackground))

                        Divider()

                        // Rows
                        ScrollView(.vertical) {
                            VStack(spacing: 0) {
                                ForEach(store.rezepte) { rezept in
                                    HStack(spacing: 0) {
                                        Text(rezept.name)
                                            .frame(width: 140, alignment: .leading)
                                            .lineLimit(1)
                                            .font(.caption)
                                            .padding(.leading, 8)

                                        ForEach(Allergen.allCases, id: \.self) { allergen in
                                            if rezept.enthaelt.contains(allergen.rawValue) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .foregroundColor(.red)
                                                    .frame(width: 28)
                                                    .font(.caption2)
                                            } else if rezept.kreuzkontamination.contains(allergen.rawValue) {
                                                Image(systemName: "exclamationmark.triangle")
                                                    .foregroundColor(.orange)
                                                    .frame(width: 28)
                                                    .font(.caption2)
                                            } else {
                                                Text("-")
                                                    .frame(width: 28)
                                                    .foregroundColor(Color(UIColor.tertiaryLabel))
                                                    .font(.caption2)
                                            }
                                        }
                                    }
                                    .padding(.vertical, 4)
                                    Divider()
                                }
                            }
                        }
                    }
                    .padding(.trailing, 8)
                }
            }

            // Legende
            HStack(spacing: 16) {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.red)
                        .font(.caption2)
                    Text("Enthält")
                        .font(.caption2)
                }
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundColor(.orange)
                        .font(.caption2)
                    Text("Kreuzkontamination")
                        .font(.caption2)
                }
            }
            .padding(8)
            .background(Color(UIColor.secondarySystemBackground))
        }
        .navigationTitle("Allergen-Matrix")
        .toolbar {
            Button("+ Rezept") { showAddSheet = true }
        }
        .sheet(isPresented: $showAddSheet) {
            AddRecipeAllergenSheet(store: store, isPresented: $showAddSheet)
        }
        .onAppear { store.refresh() }
    }
}

// MARK: - Add Recipe Allergen Sheet

@available(iOS 17.0, *)
struct AddRecipeAllergenSheet: View {
    let store: AllergenStore
    @Binding var isPresented: Bool

    @State private var name = ""
    @State private var enthaelt: Set<String> = []
    @State private var kreuz: Set<String> = []

    var body: some View {
        NavigationStack {
            Form {
                Section("Rezept") {
                    TextField("Rezeptname", text: $name)
                }

                Section("Enthält Allergen") {
                    ForEach(Allergen.allCases, id: \.self) { allergen in
                        Toggle(isOn: Binding(
                            get: { enthaelt.contains(allergen.rawValue) },
                            set: { on in
                                if on { enthaelt.insert(allergen.rawValue) }
                                else { enthaelt.remove(allergen.rawValue) }
                            }
                        )) {
                            HStack {
                                Text(allergen.rawValue)
                                    .font(.caption.bold().monospaced())
                                    .frame(width: 20)
                                Text(allergen.name)
                            }
                        }
                        .tint(.red)
                    }
                }

                Section("Kreuzkontamination möglich") {
                    ForEach(Allergen.allCases, id: \.self) { allergen in
                        if !enthaelt.contains(allergen.rawValue) {
                            Toggle(isOn: Binding(
                                get: { kreuz.contains(allergen.rawValue) },
                                set: { on in
                                    if on { kreuz.insert(allergen.rawValue) }
                                    else { kreuz.remove(allergen.rawValue) }
                                }
                            )) {
                                HStack {
                                    Text(allergen.rawValue)
                                        .font(.caption.bold().monospaced())
                                        .frame(width: 20)
                                    Text(allergen.name)
                                }
                            }
                            .tint(.orange)
                        }
                    }
                }
            }
            .navigationTitle("Rezept-Allergene")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        store.addRezept(
                            name: name,
                            enthaelt: Array(enthaelt).sorted(),
                            kreuzkontamination: Array(kreuz).sorted()
                        )
                        isPresented = false
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}
