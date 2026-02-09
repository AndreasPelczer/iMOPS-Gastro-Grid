//
//  VerantwortlicherDashboardView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 8: Verantwortlicher-Sicht — Kernel-native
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
    let einsatzID: String

    @Environment(\.managedObjectContext) private var viewContext
    @Environment(AppSession.self) private var session

    @State private var einsatz: KernelEinsatz?
    @State private var schritte: [KernelArbeitsschritt] = []
    @State private var showUebergabe = false
    @State private var showSchrittErstellen = false

    private let eskalation = KernelEskalationsService()

    private var erledigte: Int {
        schritte.filter { $0.status == .erledigt || $0.status == .abgenommen }.count
    }

    private var fortschritt: Double {
        guard !schritte.isEmpty else { return 0 }
        return Double(erledigte) / Double(schritte.count)
    }

    var body: some View {
        ScrollView {
            if let einsatz = einsatz {
                VStack(spacing: 16) {
                    statusHeader(einsatz)
                    schritteList
                    aktionenSection
                }
                .padding()
            } else {
                Text("Einsatz nicht gefunden")
                    .foregroundStyle(.secondary)
                    .padding()
            }
        }
        .navigationTitle(einsatz?.name ?? "Einsatz")
        .onAppear { refresh() }
        .refreshable { refresh() }
        .sheet(isPresented: $showUebergabe) {
            VerantwortungsUebergabeView(
                einsatzID: einsatzID,
                vonEmployeeID: session.currentUserID?.uuidString ?? "",
                onComplete: { refresh() }
            )
        }
        .sheet(isPresented: $showSchrittErstellen) {
            KernelSchrittErstellenSheet(einsatzID: einsatzID) {
                refresh()
            }
        }
    }

    private func refresh() {
        einsatz = KernelEinsatz.load(id: einsatzID)
        schritte = einsatz?.schritte ?? []
    }

    // MARK: - Status Header

    private func statusHeader(_ einsatz: KernelEinsatz) -> some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(einsatz.name)
                        .font(.title2.bold())
                    Text("Du bist verantwortlich")
                        .font(.subheadline)
                        .foregroundStyle(Color.accentColor)
                }
                Spacer()
                let ampel = eskalation.zeitAmpel(einsatz: einsatz)
                Image(systemName: ampel.sfSymbol)
                    .font(.title2)
                    .foregroundStyle(ampelFarbe(ampel))
            }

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
                KernelSchrittZeileView(schritt: schritt)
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

    private func ampelFarbe(_ ampel: ZeitAmpel) -> Color {
        switch ampel {
        case .gruen: return .green
        case .gelb: return .yellow
        case .rot: return .red
        }
    }
}

// MARK: - KernelSchrittZeileView

@available(iOS 17.0, *)
struct KernelSchrittZeileView: View {
    let schritt: KernelArbeitsschritt

    private var zugewiesene: [KernelZuordnung] { schritt.zuordnungen }

    private var maNames: String {
        let names = zugewiesene.map { $0.employeeName }
        return names.isEmpty ? "—" : names.joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: schritt.status.sfSymbol)
                .foregroundStyle(schritt.status.color)
                .font(.title3)

            VStack(alignment: .leading, spacing: 2) {
                Text(schritt.bezeichnung)
                    .font(.subheadline.bold())
                Text(maNames)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(statusText)
                .font(.caption)
                .foregroundStyle(schritt.status.color)
        }
        .padding(10)
        .background(hintergrund)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var statusText: String {
        switch schritt.status {
        case .offen: return "wartet"
        case .angenommen: return "angenommen"
        case .inArbeit: return "laeuft"
        case .erledigt: return "erledigt"
        case .blockiert: return "BLOCKIERT"
        case .abgenommen: return "abgenommen"
        }
    }

    private var hintergrund: Color {
        switch schritt.status {
        case .blockiert: return Color.red.opacity(0.08)
        case .erledigt, .abgenommen: return Color.green.opacity(0.05)
        default: return Color(.secondarySystemGroupedBackground)
        }
    }
}

// MARK: - KernelSchrittErstellenSheet

@available(iOS 17.0, *)
struct KernelSchrittErstellenSheet: View {
    let einsatzID: String
    let onCreated: () -> Void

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
    @State private var zugewieseneMA: Set<String> = []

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
                    ForEach(Array(mitarbeiter)) { ma in
                        let empID = ma.id?.uuidString ?? ""
                        Button {
                            if zugewieseneMA.contains(empID) {
                                zugewieseneMA.remove(empID)
                            } else {
                                zugewieseneMA.insert(empID)
                            }
                        } label: {
                            HStack {
                                Text(ma.name ?? "?")
                                    .foregroundStyle(.primary)
                                Spacer()
                                if zugewieseneMA.contains(empID) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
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

    private func erstellen() {
        let service = KernelDispatcherService()
        let userId = session.currentUserID?.uuidString ?? "SYSTEM"

        let schritt = service.schrittErstellen(
            einsatzID: einsatzID,
            bezeichnung: bezeichnung.trimmingCharacters(in: .whitespaces),
            anweisung: anweisung.isEmpty ? nil : anweisung,
            zeitvorgabe: Int(zeitvorgabe) ?? 0,
            level: level,
            dispatcherUserId: userId
        )

        for empID in zugewieseneMA {
            service.mitarbeiterZuweisen(
                schrittID: schritt.id,
                employeeID: empID,
                dispatcherUserId: userId
            )
        }

        onCreated()
        dismiss()
    }
}
