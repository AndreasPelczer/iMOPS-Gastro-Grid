//
//  AuditPlanView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Internes Audit-Modul (C.2) — Views
//

import SwiftUI

// MARK: - Audit Plan View

@available(iOS 17.0, *)
struct AuditPlanView: View {
    @State private var store = InternalAuditStore()
    @State private var showPlanSheet = false

    var body: some View {
        List {
            // Überfällige Abweichungen (prominent)
            if !store.ueberfaelligeAbweichungen.isEmpty {
                Section {
                    ForEach(store.ueberfaelligeAbweichungen) { dev in
                        DeviationRow(deviation: dev, highlight: true)
                    }
                } header: {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.red)
                        Text("Überfällig (\(store.ueberfaelligeAbweichungen.count))")
                    }
                }
            }

            // Geplante Audits
            let geplant = store.audits.filter { $0.status == "geplant" }
            if !geplant.isEmpty {
                Section("Geplant") {
                    ForEach(geplant) { audit in
                        AuditRow(audit: audit, store: store)
                    }
                }
            }

            // Durchgeführte Audits
            let durchgefuehrt = store.audits.filter { $0.status == "durchgefuehrt" }
            if !durchgefuehrt.isEmpty {
                Section("Durchgeführt") {
                    ForEach(durchgefuehrt) { audit in
                        NavigationLink(destination: AuditDetailView(store: store, auditId: audit.id)) {
                            AuditRowContent(audit: audit)
                        }
                    }
                }
            }

            // Abgeschlossene Audits
            let abgeschlossen = store.audits.filter { $0.status == "abgeschlossen" }
            if !abgeschlossen.isEmpty {
                Section("Abgeschlossen") {
                    ForEach(abgeschlossen) { audit in
                        NavigationLink(destination: AuditDetailView(store: store, auditId: audit.id)) {
                            AuditRowContent(audit: audit)
                        }
                    }
                }
            }

            if store.audits.isEmpty {
                Text("Noch keine Audits geplant")
                    .foregroundColor(.secondary)
            }

            // Offene Abweichungen
            if !store.offeneAbweichungen.isEmpty {
                Section("Offene Abweichungen (\(store.offeneAbweichungen.count))") {
                    ForEach(store.offeneAbweichungen) { dev in
                        DeviationRow(deviation: dev, highlight: false)
                    }
                }
            }
        }
        .navigationTitle("Interne Audits")
        .toolbar {
            Button("+ Audit planen") { showPlanSheet = true }
        }
        .sheet(isPresented: $showPlanSheet) {
            PlanAuditSheet(store: store, isPresented: $showPlanSheet)
        }
        .onAppear { store.refresh() }
    }
}

// MARK: - Audit Row

@available(iOS 17.0, *)
struct AuditRow: View {
    let audit: IFSAuditData
    let store: InternalAuditStore

    var body: some View {
        HStack {
            AuditRowContent(audit: audit)
            Spacer()
            if audit.status == "geplant" {
                Button("Starten") {
                    store.startAudit(auditId: audit.id)
                }
                .buttonStyle(.bordered)
                .tint(.blue)
            }
        }
    }
}

struct AuditRowContent: View {
    let audit: IFSAuditData

    var body: some View {
        VStack(alignment: .leading) {
            Text(audit.bereich)
                .font(.headline)
            HStack {
                Text(audit.datum)
                    .font(.caption.monospaced())
                if !audit.auditor.isEmpty {
                    Text("— \(audit.auditor)")
                        .font(.caption)
                }
            }
            .foregroundColor(.secondary)

            if audit.status == "abgeschlossen" {
                HStack(spacing: 4) {
                    Text("\(String(format: "%.0f", audit.score))%")
                        .font(.caption.bold())
                        .foregroundColor(audit.score >= 80 ? .green : .orange)
                    if audit.abweichungenAnzahl > 0 {
                        Text("\(audit.abweichungenAnzahl) Abw.")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
            }
        }
    }
}

// MARK: - Deviation Row

struct DeviationRow: View {
    let deviation: DeviationData
    var highlight: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                SeverityBadge(severity: deviation.schwere)
                Text(deviation.beschreibung)
                    .font(.subheadline)
                    .lineLimit(2)
            }
            HStack {
                if !deviation.ifsReferenz.isEmpty {
                    Text(deviation.ifsReferenz)
                        .font(.caption2.monospaced())
                }
                if !deviation.faellig.isEmpty {
                    Text("Fällig: \(deviation.faellig)")
                        .font(.caption2)
                        .foregroundColor(deviation.istUeberfaellig ? .red : .secondary)
                }
                if !deviation.verantwortlich.isEmpty {
                    Text("→ \(deviation.verantwortlich)")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(.vertical, 2)
        .listRowBackground(highlight ? Color.red.opacity(0.08) : nil)
    }
}

struct SeverityBadge: View {
    let severity: String

    var body: some View {
        Text(severity.uppercased())
            .font(.system(size: 9, weight: .bold))
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(backgroundColor)
            .foregroundColor(.white)
            .cornerRadius(3)
    }

    var backgroundColor: Color {
        switch severity {
        case "critical": return Color(red: 0.5, green: 0, blue: 0)
        case "major": return .red
        default: return .orange
        }
    }
}

// MARK: - Audit Detail View

@available(iOS 17.0, *)
struct AuditDetailView: View {
    let store: InternalAuditStore
    let auditId: String
    @State private var score: Double = 80
    @State private var showDeviationSheet = false

    private var audit: IFSAuditData? {
        store.audits.first { $0.id == auditId }
    }

    private var auditDeviations: [DeviationData] {
        store.deviations.filter { $0.auditId == auditId }
    }

    var body: some View {
        List {
            if let a = audit {
                Section("Details") {
                    LabeledContent("Bereich", value: a.bereich)
                    LabeledContent("Datum", value: a.datum)
                    LabeledContent("Auditor", value: a.auditor)
                    LabeledContent("Status", value: a.status)
                    if a.score > 0 {
                        LabeledContent("Score", value: "\(String(format: "%.0f", a.score))%")
                    }
                }

                // Abweichungen für dieses Audit
                Section("Abweichungen (\(auditDeviations.count))") {
                    Button("+ Abweichung erfassen") { showDeviationSheet = true }

                    ForEach(auditDeviations) { dev in
                        DeviationRow(deviation: dev)
                    }
                }

                // Abschließen
                if a.status == "durchgefuehrt" {
                    Section("Abschließen") {
                        VStack(alignment: .leading) {
                            Text("Score: \(Int(score))%")
                            Slider(value: $score, in: 0...100, step: 1)
                        }
                        Button("Audit abschließen") {
                            store.completeAudit(
                                auditId: auditId,
                                score: score,
                                abweichungen: auditDeviations.count
                            )
                        }
                        .tint(.green)
                    }
                }
            }
        }
        .navigationTitle(audit?.bereich ?? "Audit")
        .sheet(isPresented: $showDeviationSheet) {
            AddDeviationSheet(store: store, auditId: auditId, isPresented: $showDeviationSheet)
        }
    }
}

// MARK: - Plan Audit Sheet

@available(iOS 17.0, *)
struct PlanAuditSheet: View {
    let store: InternalAuditStore
    @Binding var isPresented: Bool

    @State private var datum = Date()
    @State private var bereich = ""
    @State private var auditor = ""
    @State private var qualifikation = ""

    private let bereiche = ["Küche", "Lager", "Wareneingang", "Personalbereich",
                            "Spülküche", "Kühlräume", "Dokumentation", "Allergen-Management"]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Datum", selection: $datum, displayedComponents: .date)
                    Picker("Bereich", selection: $bereich) {
                        Text("Auswählen…").tag("")
                        ForEach(bereiche, id: \.self) { b in Text(b).tag(b) }
                    }
                }

                Section("Auditor") {
                    TextField("Name", text: $auditor)
                    TextField("Qualifikation", text: $qualifikation)
                }
            }
            .navigationTitle("Audit planen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Planen") {
                        let df = ISO8601DateFormatter()
                        df.formatOptions = [.withFullDate]
                        store.planAudit(
                            datum: df.string(from: datum),
                            bereich: bereich,
                            auditor: auditor,
                            qualifikation: qualifikation
                        )
                        isPresented = false
                    }
                    .disabled(bereich.isEmpty)
                }
            }
        }
    }
}

// MARK: - Add Deviation Sheet

@available(iOS 17.0, *)
struct AddDeviationSheet: View {
    let store: InternalAuditStore
    let auditId: String
    @Binding var isPresented: Bool

    @State private var beschreibung = ""
    @State private var schwere = "minor"
    @State private var bereich = ""
    @State private var ifsReferenz = ""
    @State private var massnahme = ""
    @State private var verantwortlich = ""
    @State private var faellig = Date().addingTimeInterval(14 * 86400) // 14 Tage

    var body: some View {
        NavigationStack {
            Form {
                Section("Abweichung") {
                    TextField("Beschreibung", text: $beschreibung, axis: .vertical)
                        .lineLimit(2...4)
                    Picker("Schwere", selection: $schwere) {
                        Text("Minor").tag("minor")
                        Text("Major").tag("major")
                        Text("Critical").tag("critical")
                    }
                    .pickerStyle(.segmented)
                    TextField("Bereich", text: $bereich)
                    TextField("IFS-Referenz (z.B. IFS 4.2.1)", text: $ifsReferenz)
                }

                Section("Korrekturmaßnahme") {
                    TextField("Maßnahme", text: $massnahme, axis: .vertical)
                        .lineLimit(2...4)
                    TextField("Verantwortlich", text: $verantwortlich)
                    DatePicker("Fällig bis", selection: $faellig, displayedComponents: .date)
                }
            }
            .navigationTitle("Abweichung")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        let df = ISO8601DateFormatter()
                        df.formatOptions = [.withFullDate]
                        store.addDeviation(
                            auditId: auditId,
                            beschreibung: beschreibung,
                            schwere: schwere,
                            bereich: bereich,
                            ifsReferenz: ifsReferenz,
                            massnahme: massnahme,
                            verantwortlich: verantwortlich,
                            faellig: df.string(from: faellig)
                        )
                        isPresented = false
                    }
                    .disabled(beschreibung.isEmpty)
                }
            }
        }
    }
}
