//
//  MitarbeiterAufgabenView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.8/7.9: Mitarbeiter-Sicht + MA-Interaktion
//
//  Zeigt:
//  - "Hallo Max | Deine Aufgaben"
//  - Nur eigene Zuordnungen
//  - Minimale Interaktion: Start (1x), Fertig (1x), Blockiert (1x + Grund)
//  - Optional: Foto + Notiz
//
//  Nicht erlaubt:
//  - Umverteilen
//  - Event-Status aendern
//  - Andere MAs sehen
//  - Zeitvorgaben aendern
//

import SwiftUI
import CoreData

@available(iOS 17.0, *)
struct MitarbeiterAufgabenView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(AppSession.self) private var session

    @FetchRequest private var meineZuordnungen: FetchedResults<Zuordnung>

    private var statusManager: StatusManager {
        StatusManager(context: viewContext)
    }

    init() {
        // Dynamisches Predicate wird in onAppear gesetzt
        _meineZuordnungen = FetchRequest(
            entity: Zuordnung.entity(),
            sortDescriptors: [NSSortDescriptor(keyPath: \Zuordnung.startZeit, ascending: true)],
            predicate: NSPredicate(value: false) // Placeholder
        )
    }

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
        .onAppear { aktualisierePredicate() }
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
            // Zusammenfassung
            let erledigte = meineZuordnungen.filter {
                $0.zuordnungStatus == .erledigt || $0.zuordnungStatus == .abgenommen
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
            AufgabeKarteView(zuordnung: zuordnung, statusManager: statusManager) {
                try? statusManager.speichern()
            }
        }
    }

    // MARK: - Sortierung

    /// Aktive zuerst, dann offene, dann erledigte
    private func sortierung(_ a: Zuordnung, _ b: Zuordnung) -> Bool {
        let prioritaet: (Zuordnung) -> Int = { z in
            switch z.zuordnungStatus {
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

    // MARK: - Predicate

    private func aktualisierePredicate() {
        guard let userId = session.currentUserID else { return }
        meineZuordnungen.nsPredicate = NSPredicate(format: "employee.id == %@", userId as CVarArg)
    }
}

// MARK: - AufgabeKarteView

@available(iOS 17.0, *)
struct AufgabeKarteView: View {
    let zuordnung: Zuordnung
    let statusManager: StatusManager
    let onSave: () -> Void

    @Environment(AppSession.self) private var session
    @State private var showBlockiertSheet = false
    @State private var showNotiz = false
    @State private var notizText: String = ""

    private var schritt: Arbeitsschritt? { zuordnung.schritt }
    private var status: ArbeitsschrittStatus { zuordnung.zuordnungStatus }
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

                    if let einsatzName = schritt?.einsatz?.name {
                        Text(einsatzName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                // Zeitanzeige
                zeitAnzeige
            }

            // Anweisung (wenn vorhanden und Level passt)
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
            BlockiertSheet(zuordnung: zuordnung, statusManager: statusManager, onSave: onSave)
        }
    }

    // MARK: - Zeit

    @ViewBuilder
    private var zeitAnzeige: some View {
        if let schritt = schritt, schritt.zeitvorgabe > 0 {
            let eskalation = EskalationsService(context: zuordnung.managedObjectContext!)
            let ampel = eskalation.zeitAmpel(zuordnung: zuordnung)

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
                statusManager.schrittGeoeffnet(zuordnung: zuordnung, userId: userId)
                _ = statusManager.schrittStarten(zuordnung: zuordnung, userId: userId)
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
                    _ = statusManager.schrittFertig(zuordnung: zuordnung, userId: userId)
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
                _ = statusManager.blockerLoesen(zuordnung: zuordnung, userId: userId)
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

// MARK: - BlockiertSheet

@available(iOS 17.0, *)
struct BlockiertSheet: View {
    let zuordnung: Zuordnung
    let statusManager: StatusManager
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
                                        .foregroundStyle(.accent)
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
                        .disabled(ausgewaehlterGrund == nil || (ausgewaehlterGrund == .sonstiges && freitext.isEmpty))
                        .bold()
                        .tint(.red)
                }
            }
        }
    }

    private func blockieren() {
        guard let grund = ausgewaehlterGrund else { return }
        let userId = session.currentUserID?.uuidString ?? "?"
        _ = statusManager.schrittBlockieren(
            zuordnung: zuordnung,
            userId: userId,
            grund: grund,
            freitext: freitext.isEmpty ? nil : freitext
        )
        onSave()
        dismiss()
    }
}
