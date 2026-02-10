//
//  DispatcherDashboardView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 8: Dispatcher-Sicht — Kernel-native
//
//  Alle Einsatz/Schritt/Zuordnung-Daten direkt aus TheBrain.
//  Employee bleibt in CoreData (Login-Referenz).
//
//  "Dashboard = Lagebild, nicht Kontrollinstrument."
//

import SwiftUI
import CoreData

@available(iOS 17.0, *)
struct DispatcherDashboardView: View {
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(AppSession.self) private var session

    @FetchRequest(
        entity: Employee.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \Employee.name, ascending: true)],
        predicate: NSPredicate(format: "isActive == YES")
    )
    private var mitarbeiter: FetchedResults<Employee>

    @State private var einsaetze: [KernelEinsatz] = []
    @State private var blocker: [KernelZuordnung] = []
    @State private var showCreateEinsatz = false

    private let dispatcher = KernelDispatcherService()
    private let eskalation = KernelEskalationsService()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                headerSection
                blockerSection
                eventsSection
                teamSection
            }
            .padding()
        }
        .navigationTitle("Dispatcher")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showCreateEinsatz = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
            }
        }
        .sheet(isPresented: $showCreateEinsatz) {
            KernelEinsatzErstellenSheet {
                refresh()
            }
        }
        .onAppear { refresh() }
        .refreshable { refresh() }
    }

    private func refresh() {
        einsaetze = dispatcher.alleEinsaetze()
        blocker = dispatcher.offeneBlocker()
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Heute")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(Date(), format: .dateTime.day().month(.wide).year())
                    .font(.title2.bold())
            }
            Spacer()
            HStack(spacing: 16) {
                StatBadge(label: "Einsaetze", value: "\(einsaetze.count)", color: .blue)
                StatBadge(label: "Blocker", value: "\(blocker.count)", color: blocker.isEmpty ? .green : .red)
            }
        }
    }

    // MARK: - Blocker (prominent)

    @ViewBuilder
    private var blockerSection: some View {
        if !blocker.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("BLOCKER", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.red)

                ForEach(blocker) { zuordnung in
                    let schritt = KernelArbeitsschritt.load(id: zuordnung.schrittID)
                    HStack(spacing: 8) {
                        Image(systemName: zuordnung.blockiertGrund?.sfSymbol ?? "exclamationmark.circle")
                            .foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(schritt?.bezeichnung ?? "?")
                                .font(.subheadline.bold())
                            Text("\(zuordnung.employeeName) — \(zuordnung.blockiertGrund?.displayName ?? "Blockiert")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if let start = zuordnung.startZeit {
                            Text(start, format: .dateTime.hour().minute())
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(10)
                    .background(Color.red.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
    }

    // MARK: - Einsaetze

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("EINSAETZE")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            if einsaetze.isEmpty {
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        Image(systemName: "tray")
                            .font(.title)
                            .foregroundStyle(.secondary)
                        Text("Keine Einsaetze fuer heute")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(.vertical, 20)
            } else {
                ForEach(einsaetze) { einsatz in
                    KernelEinsatzKarteView(einsatz: einsatz, eskalation: eskalation)
                }
            }
        }
    }

    // MARK: - Team

    private var teamSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TEAM")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            ForEach(Array(mitarbeiter)) { ma in
                let empID = ma.id?.uuidString ?? ""
                let zuordnungen = dispatcher.zuordnungen(fuerEmployeeID: empID)
                let erledigte = zuordnungen.filter { $0.status == .erledigt || $0.status == .abgenommen }.count
                let gesamt = zuordnungen.count

                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(teamFarbe(ma).opacity(0.15))
                            .frame(width: 36, height: 36)
                        Text(initialen(ma))
                            .font(.caption.bold())
                            .foregroundStyle(teamFarbe(ma))
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(ma.name ?? "?")
                            .font(.subheadline.bold())
                        if gesamt > 0 {
                            Text("\(erledigte)/\(gesamt) Schritte")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Keine Aufgaben")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    if gesamt > 0 {
                        let hatBlocker = zuordnungen.contains { $0.status == .blockiert }
                        Image(systemName: hatBlocker ? "exclamationmark.circle.fill" :
                                erledigte == gesamt ? "checkmark.circle.fill" : "play.circle.fill")
                            .foregroundStyle(hatBlocker ? .red : erledigte == gesamt ? .green : .yellow)
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func initialen(_ emp: Employee) -> String {
        guard let name = emp.name else { return "?" }
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }

    private func teamFarbe(_ emp: Employee) -> Color {
        switch emp.phase7Rolle {
        case .mitarbeiter: return .blue
        case .schichtleiter: return .orange
        case .dispatcher: return .purple
        case .admin: return .red
        }
    }
}

// MARK: - KernelEinsatzKarteView

@available(iOS 17.0, *)
struct KernelEinsatzKarteView: View {
    let einsatz: KernelEinsatz
    let eskalation: KernelEskalationsService

    private var verantwortlicherName: String {
        guard let vID = einsatz.verantwortlicherID else { return "—" }
        let name: String? = TheBrain.shared.get("^USER.\(vID).name")
        return name ?? "?"
    }

    private var schritte: [KernelArbeitsschritt] { einsatz.schritte }

    private var erledigte: Int {
        schritte.filter { $0.status == .erledigt || $0.status == .abgenommen }.count
    }

    private var fortschritt: Double {
        guard !schritte.isEmpty else { return 0 }
        return Double(erledigte) / Double(schritte.count)
    }

    private var ampel: ZeitAmpel {
        eskalation.zeitAmpel(einsatz: einsatz)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: einsatz.status.sfSymbol)
                    .foregroundStyle(einsatz.status.color)
                Text(einsatz.name)
                    .font(.subheadline.bold())
                Text("(\(verantwortlicherName))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if ampel != .gruen {
                    Image(systemName: ampel.sfSymbol)
                        .foregroundStyle(ampel == .rot ? .red : .yellow)
                        .font(.caption)
                }
            }

            ProgressView(value: fortschritt)
                .tint(einsatz.status.color)

            HStack {
                Text("\(Int(fortschritt * 100))%")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                if let verbl = eskalation.verbleibendeMinuten(einsatz: einsatz) {
                    Spacer()
                    Text("noch \(verbl / 60):\(String(format: "%02d", verbl % 60))h")
                        .font(.caption2)
                        .foregroundStyle(ampel == .rot ? .red : .secondary)
                }

                Spacer()

                let blockerCount = schritte.filter { $0.status == .blockiert }.count
                if blockerCount > 0 {
                    Label("\(blockerCount) Blocker", systemImage: "exclamationmark.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
            }
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - StatBadge

private struct StatBadge: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(minWidth: 50)
    }
}

// MARK: - KernelEinsatzErstellenSheet

@available(iOS 17.0, *)
struct KernelEinsatzErstellenSheet: View {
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

    @FetchRequest(
        entity: Event.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \Event.startTime, ascending: false)]
    )
    private var events: FetchedResults<Event>

    @State private var selectedEventID: String?
    @State private var name: String = ""
    @State private var bereich: String = ""
    @State private var start: Date = Date()
    @State private var ende: Date = Date().addingTimeInterval(4 * 3600)
    @State private var verantwortlicherID: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Event") {
                    ForEach(Array(events)) { event in
                        Button {
                            selectedEventID = event.objectID.uriRepresentation().lastPathComponent
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(event.title ?? event.name ?? "?")
                                        .foregroundStyle(.primary)
                                    if let kunde = event.kunde, !kunde.isEmpty {
                                        Text(kunde)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                if selectedEventID == event.objectID.uriRepresentation().lastPathComponent {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                }

                Section("Einsatz") {
                    TextField("z.B. Mise en Place", text: $name)
                    TextField("Bereich (optional)", text: $bereich)
                }

                Section("Zeitfenster") {
                    DatePicker("Start", selection: $start, displayedComponents: [.date, .hourAndMinute])
                    DatePicker("Ende", selection: $ende, displayedComponents: [.date, .hourAndMinute])
                }

                Section("Verantwortlicher") {
                    ForEach(Array(mitarbeiter)) { ma in
                        Button {
                            verantwortlicherID = ma.id?.uuidString
                        } label: {
                            HStack {
                                Text(ma.name ?? "?")
                                    .foregroundStyle(.primary)
                                Spacer()
                                if verantwortlicherID == ma.id?.uuidString {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Einsatz erstellen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Erstellen") { erstellen() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                        .bold()
                }
            }
        }
    }

    private func erstellen() {
        let service = KernelDispatcherService()
        let userId = session.currentUserID?.uuidString ?? "SYSTEM"

        service.einsatzErstellen(
            eventID: selectedEventID,
            name: name.trimmingCharacters(in: .whitespaces),
            bereich: bereich.isEmpty ? nil : bereich,
            start: start,
            ende: ende,
            verantwortlicherID: verantwortlicherID,
            dispatcherUserId: userId
        )

        onCreated()
        dismiss()
    }
}
