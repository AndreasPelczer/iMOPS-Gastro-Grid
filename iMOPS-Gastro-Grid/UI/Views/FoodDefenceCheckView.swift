//
//  FoodDefenceCheckView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Food Defence Checkliste (B.1) — Views
//

import SwiftUI

// MARK: - Food Defence Check View

@available(iOS 17.0, *)
struct FoodDefenceCheckView: View {
    @State private var store = FoodDefenceStore()
    @State private var activeCheckDatum: String?

    var body: some View {
        List {
            // Aktive Checkliste
            if let datum = activeCheckDatum, let check = store.loadCheck(datum: datum) {
                Section("Aktuelle Prüfung (\(datum))") {
                    ForEach(check.items) { item in
                        FoodDefenceItemRow(item: item) { antwort in
                            store.answerItem(datum: datum, index: item.index, antwort: antwort)
                        }
                    }
                }

                Section {
                    HStack {
                        Text("Score")
                            .font(.headline)
                        Spacer()
                        Text("\(String(format: "%.0f", check.score))%")
                            .font(.title2.bold())
                            .foregroundColor(check.score >= 80 ? .green : check.score >= 60 ? .orange : .red)
                    }

                    Button("Prüfung abschließen") {
                        store.completeCheck(datum: datum)
                        activeCheckDatum = nil
                    }
                }
            } else {
                Section {
                    Button("Neue Food Defence Prüfung") {
                        activeCheckDatum = store.startCheck()
                    }
                }
            }

            // Historie
            if !store.checks.isEmpty {
                Section("Historie") {
                    ForEach(store.checks) { check in
                        HStack {
                            Text(check.datum)
                                .font(.caption.monospaced())
                            Spacer()
                            Text("\(String(format: "%.0f", check.score))%")
                                .font(.caption.bold())
                                .foregroundColor(check.score >= 80 ? .green : .orange)
                        }
                    }
                }
            }
        }
        .navigationTitle("Food Defence")
        .onAppear { store.refresh() }
    }
}

// MARK: - Item Row

struct FoodDefenceItemRow: View {
    let item: FoodDefenceItemData
    var onAnswer: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.kategorie)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text(item.frage)
                .font(.subheadline)

            HStack(spacing: 8) {
                AnswerButton(label: "Ja", selected: item.antwort == "ja", color: .green) {
                    onAnswer("ja")
                }
                AnswerButton(label: "Nein", selected: item.antwort == "nein", color: .red) {
                    onAnswer("nein")
                }
                AnswerButton(label: "N/A", selected: item.antwort == "n/a", color: .secondary) {
                    onAnswer("n/a")
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct AnswerButton: View {
    let label: String
    let selected: Bool
    let color: Color
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.caption.bold())
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(selected ? color : Color.clear)
                .foregroundColor(selected ? .white : color)
                .cornerRadius(6)
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(color, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
