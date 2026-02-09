//
//  MitarbeiterAufgabenView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 8: Mitarbeiter-Sicht + MA-Interaktion — Kernel-native
//
//  Zeigt:
//  - "Hallo Max | Deine Aufgaben"
//  - Nur eigene Zuordnungen (aus TheBrain)
//  - Minimale Interaktion: Start (1x), Fertig (1x), Blockiert (1x + Grund)
//
//  Nicht erlaubt:
//  - Umverteilen, Event-Status aendern, Andere MAs sehen, Zeitvorgaben aendern
//

import SwiftUI

@available(iOS 17.0, *)
struct MitarbeiterAufgabenView: View {
    @Environment(AppSession.self) private var session

    @State private var meineZuordnungen: [KernelZuordnung] = []

    private let statusManager = KernelStatusManager()

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                begruessung
                if meineZuordnungen.isEmpty {
                    leererZustand
                } else {
                    aufgabenListe
                }
            }
            .padding()
        }
        .navigationTitle("Meine Aufgaben")
        .onAppear { refresh() }
        .refreshable { refresh() }
    }

    private func refresh() {
        guard let userId = session.currentUserID?.uuidString else { return }
        meineZuordnungen = KernelZuordnung.loadForEmployee(employeeID: userId)
    }

    // MARK: - Begruessung

    private var begruessung: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Hallo \(session.currentUserName ?? "?")")
                    .font(.title2.bold())
                Text("Deine Aufgaben")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            let erledigte = meineZuordnungen.filter {
                $0.status == .erledigt || $0.status == .abgenommen
            }.count
            Text("\(erledigte)/\(meineZuordnungen.count)")
                .font(.title.bold())
                .foregroundStyle(erledigte == meineZuordnungen.count && !meineZuordnungen.isEmpty ? .green : .primary)
        }
    }

    // MARK: - Leerer Zustand

    private var leererZustand: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "checkmark.circle")
                .font(.system(size: 50))
                .foregroundStyle(.secondary)
            Text("Keine Aufgaben zugeteilt")
                .font(.headline)
            Text("Dein Dispatcher wird dir Aufgaben zuweisen.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(minHeight: 200)
    }

    // MARK: - Aufgabenliste

    private var aufgabenListe: some View {
        ForEach(meineZuordnungen.sorted(by: sortierung)) { zuordnung in
            KernelAufgabeKarteView(zuordnung: zuordnung, statusManager: statusManager) {
                refresh()
            }
        }
    }

    /// Aktive zuerst, dann offene, dann erledigte
    private func sortierung(_ a: KernelZuordnung, _ b: KernelZuordnung) -> Bool {
        let prioritaet: (KernelZuordnung) -> Int = { z in
            switch z.status {
            case .blockiert: return 0
            case .inArbeit: return 1
            case .angenommen: return 2
            case .offen: return 3
            case .erledigt: return 4
            case .abgenommen: return 5
            }
        }
        return prioritaet(a) < prioritaet(b)
    }
}

// MARK: - KernelAufgabeKarteView

@available(iOS 17.0, *)
struct KernelAufgabeKarteView: View {
    let zuordnung: KernelZuordnung
    let statusManager: KernelStatusManager
    let onSave: () -> Void

    @Environment(AppSession.self) private var session
    @State private var showBlockiertSheet = false

    private var schritt: KernelArbeitsschritt? {
        KernelArbeitsschritt.load(id: zuordnung.schrittID)
    }
    private var status: ArbeitsschrittStatus { zuordnung.status }
    private var userId: String { session.currentUserID?.uuidString ?? "?" }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Kopfzeile
            HStack {
                Image(systemName: status.sfSymbol)
                    .foregroundStyle(status.color)
                    .font(.title3)

                VStack(alignment: .leading, spacing: 2) {
                    Text(schritt?.bezeichnung ?? "?")
                        .font(.headline)

                    if let einsatzID = schritt?.einsatzID,
                       let einsatz = KernelEinsatz.load(id: einsatzID) {
                        Text(einsatz.name)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                zeitAnzeige
            }

            // Anweisung
            if let anweisung = schritt?.anweisung, !anweisung.isEmpty {
                Text(anweisung)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 2)
            }

            // Blockiert-Info
            if status == .blockiert {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Text("Du hast blockiert: \"\(zuordnung.blockiertGrund?.displayName ?? "?")\"")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            // Aktionen
            aktionsButtons
        }
        .padding(12)
        .background(kartenHintergrund)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .sheet(isPresented: $showBlockiertSheet) {
            KernelBlockiertSheet(zuordnung: zuordnung, statusManager: statusManager, onSave: onSave)
        }
    }

    // MARK: - Zeit

    @ViewBuilder
    private var zeitAnzeige: some View {
        if let schritt = schritt, schritt.zeitvorgabe > 0 {
            let eskalation = KernelEskalationsService()
            let ampel = eskalation.zeitAmpel(zuordnung: zuordnung, zeitvorgabeMinuten: schritt.zeitvorgabe)

            VStack(alignment: .trailing, spacing: 2) {
                Text("noch \(schritt.zeitvorgabe) Min")
                    .font(.caption2)
                    .foregroundStyle(ampelFarbe(ampel))
                if ampel != .gruen {
                    Image(systemName: ampel.sfSymbol)
                        .font(.caption)
                        .foregroundStyle(ampelFarbe(ampel))
                }
            }
        }
    }

    // MARK: - Aktionen

    @ViewBuilder
    private var aktionsButtons: some View {
        switch status {
        case .offen, .angenommen:
            Button {
                var z = zuordnung
                statusManager.schrittGeoeffnet(zuordnung: &z, userId: userId)
                _ = statusManager.schrittStarten(zuordnung: &z, userId: userId)
                onSave()
            } label: {
                Label("Start", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)

        case .inArbeit:
            HStack(spacing: 10) {
                Button {
                    var z = zuordnung
                    _ = statusManager.schrittFertig(zuordnung: &z, userId: userId)
                    onSave()
                } label: {
                    Label("Fertig", systemImage: "checkmark")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)

                Button {
                    showBlockiertSheet = true
                } label: {
                    Label("Blockiert", systemImage: "exclamationmark.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.red)
            }

        case .blockiert:
            Button {
                var z = zuordnung
                _ = statusManager.blockerLoesen(zuordnung: &z, userId: userId)
                onSave()
            } label: {
                Label("Problem geloest — Weiter", systemImage: "arrow.forward")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)

        case .erledigt, .abgenommen:
            HStack {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Erledigt")
                    .font(.subheadline)
                    .foregroundStyle(.green)
                if let dauer = zuordnung.dauerMinuten {
                    Spacer()
                    Text("\(dauer) Min")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Helpers

    private var kartenHintergrund: Color {
        switch status {
        case .blockiert: return Color.red.opacity(0.06)
        case .erledigt, .abgenommen: return Color.green.opacity(0.04)
        case .inArbeit: return Color.yellow.opacity(0.04)
        default: return Color(.secondarySystemGroupedBackground)
        }
    }

    private func ampelFarbe(_ ampel: ZeitAmpel) -> Color {
        switch ampel {
        case .gruen: return .green
        case .gelb: return .yellow
        case .rot: return .red
        }
    }
}

// MARK: - KernelBlockiertSheet

@available(iOS 17.0, *)
struct KernelBlockiertSheet: View {
    let zuordnung: KernelZuordnung
    let statusManager: KernelStatusManager
    let onSave: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSession.self) private var session

    @State private var ausgewaehlterGrund: BlockiertGrund?
    @State private var freitext: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Was ist das Problem?") {
                    ForEach(BlockiertGrund.allCases) { grund in
                        Button {
                            ausgewaehlterGrund = grund
                        } label: {
                            HStack {
                                Image(systemName: grund.sfSymbol)
                                    .frame(width: 28)
                                    .foregroundStyle(.red)
                                Text(grund.displayName)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if ausgewaehlterGrund == grund {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                }

                if ausgewaehlterGrund == .sonstiges {
                    Section("Beschreibung") {
                        TextField("Was genau ist das Problem?", text: $freitext, axis: .vertical)
                            .lineLimit(2...4)
                    }
                }
            }
            .navigationTitle("Schritt blockieren")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Blockieren") { blockieren() }
                        .disabled(blockierenDisabled)
                        .bold()
                        .tint(.red)
                }
            }
        }
    }

    private var blockierenDisabled: Bool {
        ausgewaehlterGrund == nil || (ausgewaehlterGrund == .sonstiges && freitext.isEmpty)
    }

    private func blockieren() {
        guard let grund = ausgewaehlterGrund else { return }
        let userId = session.currentUserID?.uuidString ?? "?"
        var z = zuordnung
        _ = statusManager.schrittBlockieren(
            zuordnung: &z,
            userId: userId,
            grund: grund,
            freitext: freitext.isEmpty ? nil : freitext
        )
        onSave()
        dismiss()
    }
}
