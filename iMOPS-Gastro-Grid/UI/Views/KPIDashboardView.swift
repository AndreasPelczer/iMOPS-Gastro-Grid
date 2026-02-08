//
//  KPIDashboardView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: KPI-Dashboard (C.1) — Views
//

import SwiftUI

// MARK: - KPI Dashboard

@available(iOS 17.0, *)
struct KPIDashboardView: View {
    @State private var store = KPIStore()
    @State private var showEditSheet = false
    @State private var editType: IFSMetricType?

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(IFSMetricType.allCases, id: \.self) { type in
                    KPICard(type: type, store: store)
                        .onTapGesture {
                            editType = type
                            showEditSheet = true
                        }
                }
            }
            .padding()
        }
        .navigationTitle("KPIs")
        .sheet(isPresented: $showEditSheet) {
            if let type = editType {
                EditKPISheet(store: store, type: type, isPresented: $showEditSheet)
            }
        }
        .onAppear { store.refresh() }
    }
}

// MARK: - KPI Card

@available(iOS 17.0, *)
struct KPICard: View {
    let type: IFSMetricType
    let store: KPIStore

    private var latest: KPIData? { store.latestMetric(type: type) }
    private var previous: KPIData? { store.previousMetric(type: type) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: type.icon)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(type.displayName)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            if let data = latest {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(String(format: "%.1f", data.wert))
                        .font(.title2.bold())
                    Text(type.unit)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }

                HStack(spacing: 4) {
                    // Trend
                    if let prev = previous {
                        let diff = data.wert - prev.wert
                        let better = type.lowerIsBetter ? diff < 0 : diff > 0
                        Image(systemName: diff > 0 ? "arrow.up.right" : diff < 0 ? "arrow.down.right" : "arrow.right")
                            .font(.caption2)
                            .foregroundColor(better ? .green : .red)
                    }

                    Text("Ziel: \(String(format: "%.1f", data.ziel))")
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    Spacer()

                    if data.isOnTarget {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption2)
                            .foregroundColor(.green)
                    } else {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.caption2)
                            .foregroundColor(.orange)
                    }
                }
            } else {
                Text("Keine Daten")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(12)
    }
}

// MARK: - Edit KPI Sheet

@available(iOS 17.0, *)
struct EditKPISheet: View {
    let store: KPIStore
    let type: IFSMetricType
    @Binding var isPresented: Bool

    @State private var wert: Double = 0
    @State private var ziel: Double = 0
    @State private var notizen = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("\(type.displayName) (\(type.unit))") {
                    VStack(alignment: .leading) {
                        Text("Aktueller Wert: \(String(format: "%.1f", wert))")
                        Slider(value: $wert, in: 0...100, step: 0.5)
                    }
                    VStack(alignment: .leading) {
                        Text("Ziel: \(String(format: "%.1f", ziel))")
                        Slider(value: $ziel, in: 0...100, step: 0.5)
                    }
                }

                Section("Notizen") {
                    TextField("Notizen", text: $notizen, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle(type.displayName)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        store.setMetric(type: type, wert: wert, ziel: ziel, notizen: notizen)
                        isPresented = false
                    }
                }
            }
            .onAppear {
                if let existing = store.latestMetric(type: type) {
                    wert = existing.wert
                    ziel = existing.ziel
                    notizen = existing.notizen
                }
            }
        }
    }
}
