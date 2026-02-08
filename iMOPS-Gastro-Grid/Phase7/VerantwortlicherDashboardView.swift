//
//  VerantwortlicherDashboardView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.8: Verantwortlicher-Sicht
//
//  Zeigt:
//  - "Du bist verantwortlich" fuer Einsatz X
//  - Alle Schritte mit Status + zugewiesenen MAs
//  - Fortschrittsbalken + verbleibende Zeit
//  - Blocker prominent
//  - Aktionen: Uebergeben, Schritt hinzufuegen
//

import SwiftUI
import CoreData

@available(iOS 17.0, *)
struct VerantwortlicherDashboardView: View {
    let einsatz: Einsatz

    @Environment(\.managedObjectContext) private var viewContext
    @Environment(AppSession.self) private var session

    @State private var showUebergabe = false
    @State private var showSchrittErstellen = false

    private var eskalation: EskalationsService {
        EskalationsService(context: viewContext)
    }

    private var schritte: [Arbeitsschritt] {
        einsatz.schritteArray
    }

    private var erledigte: Int {
        schritte.filter { $0.schrittStatus == .erledigt || $0.schrittStatus == .abgenommen }.count
    }

    private var fortschritt: Double {
        guard !schritte.isEmpty else { return 0 }
        return Double(erledigte) / Double(schritte.count)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                statusHeader
                schritteList
                aktionenSection
            }
            .padding()
        }
        .navigationTitle(einsatz.name ?? "Einsatz")
        .sheet(isPresented: $showUebergabe) {
            if let currentUser = currentEmployee {
                VerantwortungsUebergabeView(
                    einsatz: einsatz,
                    vonEmployee: currentUser,
                    onComplete: {}
                )
            }
        }
        .sheet(isPresented: $showSchrittErstellen) {
            SchrittErstellenSheet(einsatz: einsatz)
        }
    }

    // MARK: - Status Header

    private var statusHeader: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(einsatz.name ?? "?")
                        .font(.title2.bold())
                    Text("Du bist verantwortlich")
                        .font(.subheadline)
                        .foregroundStyle(.accent)
                }
                Spacer()
                // Ampel
                let ampel = eskalation.zeitAmpel(einsatz: einsatz)
                Image(systemName: ampel.sfSymbol)
                    .font(.title2)
                    .foregroundStyle(ampelFarbe(ampel))
            }

            // Fortschrittsbalken
            VStack(spacing: 4) {
                ProgressView(value: fortschritt)
                    .tint(einsatz.status.color)

                HStack {
                    Text("\(Int(fortschritt * 100))%")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let verbl = eskalation.verbleibendeMinuten(einsatz: einsatz) {
                        Text("noch \(verbl / 60):\(String(format: "%02d", verbl % 60))h")
                            .font(.caption2.bold())
                            .foregroundStyle(verbl < 30 ? .red : .secondary)
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Schritte

    private var schritteList: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(schritte) { schritt in
                SchrittZeileView(schritt: schritt)
            }

            if schritte.isEmpty {
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "list.bullet")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("Noch keine Schritte angelegt")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 20)
            }
        }
    }

    // MARK: - Aktionen

    private var aktionenSection: some View {
        HStack(spacing: 12) {
            Button {
                showUebergabe = true
            } label: {
                Label("Uebergeben", systemImage: "arrow.right.arrow.left")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Button {
                showSchrittErstellen = true
            } label: {
                Label("Schritt hinzufuegen", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Helpers

    private var currentEmployee: Employee? {
        guard let userId = session.currentUserID else { return nil }
        let request: NSFetchRequest<Employee> = Employee.fetchRequest()
        request.predicate = NSPredicate(format: "id == %@", userId as CVarArg)
        request.fetchLimit = 1
        return try? viewContext.fetch(request).first
    }

    private func ampelFarbe(_ ampel: ZeitAmpel) -> Color {
        switch ampel {
        case .gruen: return .green
        case .gelb: return .yellow
        case .rot: return .red
        }
    }
}

// MARK: - SchrittZeileView

@available(iOS 17.0, *)
struct SchrittZeileView: View {
    let schritt: Arbeitsschritt

    private var zugewiesene: [Zuordnung] {
        schritt.zuordnungenArray
    }

    private var maNames: String {
        let names = zugewiesene.compactMap { $0.employee?.name }
        return names.isEmpty ? "—" : names.joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: 10) {
            // Status-Icon
            Image(systemName: schritt.schrittStatus.sfSymbol)
                .foregroundStyle(schritt.schrittStatus.color)
                .font(.title3)

            // Bezeichnung + MAs
            VStack(alignment: .leading, spacing: 2) {
                Text(schritt.bezeichnung ?? "?")
                    .font(.subheadline.bold())
                Text(maNames)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Status-Text
            Text(statusText)
                .font(.caption)
                .foregroundStyle(schritt.schrittStatus.color)
        }
        .padding(10)
        .background(hintergrund)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var statusText: String {
        switch schritt.schrittStatus {
        case .offen: return "wartet"
        case .angenommen: return "angenommen"
        case .inArbeit: return "laeuft"
        case .erledigt: return "erledigt"
        case .blockiert: return "BLOCKIERT"
        case .abgenommen: return "abgenommen"
        }
    }

    private var hintergrund: Color {
        switch schritt.schrittStatus {
        case .blockiert: return Color.red.opacity(0.08)
        case .erledigt, .abgenommen: return Color.green.opacity(0.05)
        default: return Color(.secondarySystemGroupedBackground)
        }
    }
}

// MARK: - SchrittErstellenSheet

@available(iOS 17.0, *)
struct SchrittErstellenSheet: View {
    let einsatz: Einsatz

    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSession.self) private var session

    @FetchRequest(
        entity: Employee.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \Employee.name, ascending: true)],
        predicate: NSPredicate(format: "isActive == YES")
    )
    private var mitarbeiter: FetchedResults<Employee>

    @State private var bezeichnung: String = ""
    @State private var anweisung: String = ""
    @State private var zeitvorgabe: String = ""
    @State private var level: AnweisungsLevel = .profi
    @State private var zugewieseneMA: Set<UUID> = []

    var body: some View {
        NavigationStack {
            Form {
                Section("Arbeitsschritt") {
                    TextField("z.B. Gemuese schneiden", text: $bezeichnung)
                    TextField("Anweisung (optional)", text: $anweisung, axis: .vertical)
                        .lineLimit(2...4)
                    HStack {
                        Text("Zeitvorgabe (Min)")
                        Spacer()
                        TextField("z.B. 45", text: $zeitvorgabe)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                }

                Section("Anweisungs-Level") {
                    Picker("Level", selection: $level) {
                        ForEach(AnweisungsLevel.allCases) { l in
                            Text(l.displayName).tag(l)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(level.beschreibung)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Mitarbeiter zuweisen") {
                    ForEach(mitarbeiter) { ma in
                        Button {
                            toggleMA(ma)
                        } label: {
                            HStack {
                                Text(ma.name ?? "?")
                                    .foregroundStyle(.primary)
                                Spacer()
                                if let id = ma.id, zugewieseneMA.contains(id) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.accent)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Schritt erstellen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Erstellen") { erstellen() }
                        .disabled(bezeichnung.trimmingCharacters(in: .whitespaces).isEmpty)
                        .bold()
                }
            }
        }
    }

    private func toggleMA(_ ma: Employee) {
        guard let id = ma.id else { return }
        if zugewieseneMA.contains(id) {
            zugewieseneMA.remove(id)
        } else {
            zugewieseneMA.insert(id)
        }
    }

    private func erstellen() {
        let dispatcher = DispatcherService(context: viewContext)
        let userId = session.currentUserID?.uuidString ?? "SYSTEM"

        let schritt = dispatcher.schrittErstellen(
            einsatz: einsatz,
            bezeichnung: bezeichnung.trimmingCharacters(in: .whitespaces),
            anweisung: anweisung.isEmpty ? nil : anweisung,
            zeitvorgabe: Int(zeitvorgabe) ?? 0,
            level: level,
            dispatcherUserId: userId
        )

        // MAs zuweisen
        let alleMAs = mitarbeiter.filter { ma in
            guard let id = ma.id else { return false }
            return zugewieseneMA.contains(id)
        }
        for ma in alleMAs {
            dispatcher.mitarbeiterZuweisen(
                schritt: schritt,
                employee: ma,
                dispatcherUserId: userId
            )
        }

        try? dispatcher.speichern()
        dismiss()
    }
}
