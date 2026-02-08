//
//  HygieneCockpitView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 6: Hygiene-Cockpit — 5 Ampel-Kacheln + Schnellaktionen.
//  Zeigt den Live-Status aller HACCP-relevanten Bereiche auf einen Blick.
//  Gastro-Look: Anthrazit, Terrakotta, keine Panik-UI.
//

import SwiftUI

// MARK: - Status Level

enum HygieneStatusLevel {
    case green
    case orange
    case red
    case gray

    var color: Color {
        switch self {
        case .green: return Color(red: 0.30, green: 0.69, blue: 0.31)
        case .orange: return Color(red: 1.00, green: 0.65, blue: 0.15)
        case .red: return Color(red: 0.91, green: 0.35, blue: 0.24)
        case .gray: return .secondary
        }
    }

    var icon: String {
        switch self {
        case .green: return "checkmark.circle.fill"
        case .orange: return "exclamationmark.triangle.fill"
        case .red: return "xmark.circle.fill"
        case .gray: return "questionmark.circle.fill"
        }
    }
}

// MARK: - Status Card

struct StatusCard: View {
    let title: String
    let systemImage: String
    let status: HygieneStatusLevel
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(status.color)
                Spacer()
                Image(systemName: status.icon)
                    .font(.caption)
                    .foregroundStyle(status.color)
            }

            Text(title)
                .font(.caption.bold())
                .foregroundStyle(.primary)

            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(12)
        .background(Color(red: 0.14, green: 0.14, blue: 0.16))
        .cornerRadius(12)
    }
}

// MARK: - Hygiene Cockpit View

@available(iOS 17.0, *)
struct HygieneCockpitView: View {
    @State private var tempStore = TemperatureStore()
    @State private var cleanStore = CleaningStore()
    @State private var supplierStore = SupplierStore()
    @State private var pestStore = PestControlStore()

    @State private var showTempSheet = false
    @State private var showCleanSheet = false

    private let brain = TheBrain.shared

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // MARK: Ampel-Kacheln
                LazyVGrid(columns: columns, spacing: 12) {
                    NavigationLink {
                        TemperatureCockpitDetail(store: tempStore)
                    } label: {
                        StatusCard(
                            title: "Temperatur",
                            systemImage: "thermometer.medium",
                            status: temperatureStatus,
                            detail: temperatureDetail
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        CleaningDashboardView()
                    } label: {
                        StatusCard(
                            title: "Reinigung",
                            systemImage: "sparkles",
                            status: cleaningStatus,
                            detail: cleaningDetail
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        SupplierListView()
                    } label: {
                        StatusCard(
                            title: "Lieferanten",
                            systemImage: "truck.box.fill",
                            status: supplierStatus,
                            detail: supplierDetail
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        PestControlMapView()
                    } label: {
                        StatusCard(
                            title: "Schaedlinge",
                            systemImage: "ant.fill",
                            status: pestStatus,
                            detail: pestDetail
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        IntegrityView(
                            auditTrail: brain.auditTrail,
                            journal: brain.journal
                        )
                    } label: {
                        StatusCard(
                            title: "Audit-Chain",
                            systemImage: "checkmark.shield",
                            status: auditStatus,
                            detail: auditDetail
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal)

                // MARK: Schnellaktionen
                VStack(alignment: .leading, spacing: 12) {
                    Text("Schnellaktionen")
                        .font(.headline)
                        .padding(.horizontal)

                    HStack(spacing: 12) {
                        CockpitQuickAction(
                            title: "Temperatur",
                            icon: "thermometer.medium",
                            color: .orange
                        ) {
                            showTempSheet = true
                        }

                        CockpitQuickAction(
                            title: "Reinigung",
                            icon: "sparkles",
                            color: .blue
                        ) {
                            showCleanSheet = true
                        }

                        NavigationLink {
                            SupplierListView()
                        } label: {
                            CockpitQuickLabel(
                                title: "Wareneingang",
                                icon: "shippingbox",
                                color: Color(red: 0.30, green: 0.69, blue: 0.31)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
        .background(Color(red: 0.10, green: 0.10, blue: 0.12))
        .navigationTitle("Hygiene-Cockpit")
        .onAppear {
            tempStore.refresh()
            cleanStore.refresh()
            supplierStore.refresh()
            pestStore.refresh()
        }
        .refreshable {
            tempStore.refresh()
            cleanStore.refresh()
            supplierStore.refresh()
            pestStore.refresh()
        }
        .sheet(isPresented: $showTempSheet) {
            QuickTemperatureSheet(isPresented: $showTempSheet)
        }
        .sheet(isPresented: $showCleanSheet) {
            QuickCleaningSheet(isPresented: $showCleanSheet)
        }
    }

    // MARK: - Status Aggregation

    private var temperatureStatus: HygieneStatusLevel {
        let readings = tempStore.todayReadings
        if readings.isEmpty { return .gray }
        let abw = readings.filter { !$0.ok }.count
        if abw == 0 { return .green }
        if abw <= 2 { return .orange }
        return .red
    }

    private var temperatureDetail: String {
        let readings = tempStore.todayReadings
        if readings.isEmpty { return "Noch keine Messung heute" }
        let abw = readings.filter { !$0.ok }.count
        if abw == 0 { return "\(readings.count) Messungen, alle OK" }
        return "\(abw) Abweichung\(abw > 1 ? "en" : "") von \(readings.count)"
    }

    private var cleaningStatus: HygieneStatusLevel {
        let due = cleanStore.dueToday
        let done = cleanStore.todayRecords
        if cleanStore.schedules.isEmpty { return .gray }
        if due.isEmpty { return .green }
        let ratio = Double(done.count) / Double(done.count + due.count)
        if ratio >= 0.5 { return .orange }
        return .red
    }

    private var cleaningDetail: String {
        let due = cleanStore.dueToday.count
        let done = cleanStore.todayRecords.count
        if cleanStore.schedules.isEmpty { return "Keine Plaene eingerichtet" }
        if due == 0 { return "\(done) erledigt, alles geschafft" }
        return "\(due) noch offen, \(done) erledigt"
    }

    private var supplierStatus: HygieneStatusLevel {
        let active = supplierStore.suppliers.filter { $0.aktiv }
        if active.isEmpty { return .gray }
        let expired = active.filter { $0.zertifikatAbgelaufen }.count
        let dRated = active.filter { $0.letztesRating == "D" }.count
        if expired > 0 || dRated > 0 { return .red }
        let cRated = active.filter { $0.letztesRating == "C" }.count
        if cRated > 0 { return .orange }
        return .green
    }

    private var supplierDetail: String {
        let active = supplierStore.suppliers.filter { $0.aktiv }
        if active.isEmpty { return "Keine Lieferanten angelegt" }
        let expired = active.filter { $0.zertifikatAbgelaufen }.count
        if expired > 0 { return "\(expired) Zertifikat\(expired > 1 ? "e" : "") abgelaufen" }
        return "\(active.count) aktiv, alle konform"
    }

    private var pestStatus: HygieneStatusLevel {
        let stations = pestStore.stations.filter { $0.aktiv }
        if stations.isEmpty { return .gray }
        let due = pestStore.dueStations.count
        if due == 0 { return .green }
        if due <= 2 { return .orange }
        return .red
    }

    private var pestDetail: String {
        let stations = pestStore.stations.filter { $0.aktiv }
        if stations.isEmpty { return "Keine Stationen eingerichtet" }
        let due = pestStore.dueStations.count
        if due == 0 { return "\(stations.count) Stationen, alle kontrolliert" }
        return "\(due) Kontrolle\(due > 1 ? "n" : "") faellig"
    }

    private var auditStatus: HygieneStatusLevel {
        guard let lastCheck = IntegrityVerifier.loadLastCheckResult() else { return .gray }
        return lastCheck.isValid ? .green : .red
    }

    private var auditDetail: String {
        guard let lastCheck = IntegrityVerifier.loadLastCheckResult() else {
            return "Noch nicht geprueft"
        }
        if lastCheck.isValid {
            return "Chain intakt, \(brain.auditTrail?.entryCount ?? 0) Eintraege"
        }
        return "Abweichung gefunden"
    }
}

// MARK: - Cockpit Quick Action

private struct CockpitQuickAction: View {
    let title: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CockpitQuickLabel(title: title, icon: icon, color: color)
        }
        .buttonStyle(.plain)
    }
}

private struct CockpitQuickLabel: View {
    let title: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 12))

            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Temperature Cockpit Detail

@available(iOS 17.0, *)
struct TemperatureCockpitDetail: View {
    let store: TemperatureStore

    var body: some View {
        List {
            if store.todayReadings.isEmpty {
                Section {
                    Text("Heute noch keine Temperaturen gemessen.")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section("Heute (\(store.todayReadings.count))") {
                    ForEach(store.todayReadings) { r in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.ort).font(.subheadline)
                                Text(r.typLabel).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(String(format: "%.1f", r.wert))°C")
                                .font(.body.monospaced().bold())
                                .foregroundStyle(r.ok ? .primary : Color(red: 0.91, green: 0.35, blue: 0.24))
                            Image(systemName: r.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(r.ok
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : Color(red: 0.91, green: 0.35, blue: 0.24))
                        }
                    }
                }
            }

            if !store.recentReadings.isEmpty {
                Section("Letzte Messungen") {
                    ForEach(store.recentReadings.prefix(15)) { r in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.ort).font(.subheadline)
                                Text(r.datum).font(.caption2).foregroundStyle(.tertiary)
                            }
                            Spacer()
                            Text("\(String(format: "%.1f", r.wert))°C")
                                .font(.caption.monospaced())
                            Image(systemName: r.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundStyle(r.ok
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : Color(red: 0.91, green: 0.35, blue: 0.24))
                                .font(.caption)
                        }
                    }
                }
            }
        }
        .navigationTitle("Temperaturen")
    }
}
