//
//  DispatcherDashboardView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.8: Dispatcher-Sicht — Das Lagebild
//
//  Zeigt:
//  - Alle Events mit Status + Fortschritt
//  - Team-Uebersicht (wer macht was)
//  - Offene Blocker prominent
//  - Ampel-Farben fuer Zeitdruck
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
        entity: Event.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \Event.eventStartTime, ascending: true)],
        predicate: NSPredicate(format: "eventStartTime >= %@ OR einsaetze.@count > 0",
                               Calendar.current.startOfDay(for: Date()) as NSDate)
    )
    private var events: FetchedResults<Event>

    @FetchRequest(
        entity: Employee.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \Employee.name, ascending: true)],
        predicate: NSPredicate(format: "isActive == YES")
    )
    private var mitarbeiter: FetchedResults<Employee>

    @State private var showCreateEinsatz = false
    @State private var selectedEvent: Event?

    private var eskalation: EskalationsService {
        EskalationsService(context: viewContext)
    }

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
            if let event = selectedEvent {
                EinsatzErstellenSheet(event: event)
            }
        }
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
            // Zusammenfassung
            HStack(spacing: 16) {
                StatBadge(
                    label: "Events",
                    value: "\(alleEinsaetze.count)",
                    color: .blue
                )
                StatBadge(
                    label: "Blocker",
                    value: "\(alleBlocker.count)",
                    color: alleBlocker.isEmpty ? .green : .red
                )
            }
        }
    }

    // MARK: - Blocker (prominent)

    @ViewBuilder
    private var blockerSection: some View {
        if !alleBlocker.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("BLOCKER", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.bold())
                    .foregroundStyle(.red)

                ForEach(alleBlocker, id: \.id) { zuordnung in
                    HStack(spacing: 8) {
                        Image(systemName: zuordnung.blockiertGrund?.sfSymbol ?? "exclamationmark.circle")
                            .foregroundStyle(.red)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(zuordnung.schritt?.bezeichnung ?? "?")
                                .font(.subheadline.bold())
                            Text("\(zuordnung.employee?.name ?? "?") — \(zuordnung.blockiertGrund?.displayName ?? "Blockiert")")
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

    // MARK: - Events

    private var eventsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("EVENTS")
                .font(.caption.bold())
                .foregroundStyle(.secondary)

            if alleEinsaetze.isEmpty {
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
                ForEach(alleEinsaetze, id: \.id) { einsatz in
                    EinsatzKarteView(
                        einsatz: einsatz,
                        eskalation: eskalation
                    )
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

            ForEach(mitarbeiter) { ma in
                let zuordnungen = zuordnungenFuer(ma)
                let erledigte = zuordnungen.filter { $0.zuordnungStatus == .erledigt || $0.zuordnungStatus == .abgenommen }.count
                let gesamt = zuordnungen.count

                HStack(spacing: 12) {
                    // Initialen-Kreis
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

                    // Mini-Fortschritts-Indikator
                    if gesamt > 0 {
                        let hatBlocker = zuordnungen.contains { $0.zuordnungStatus == .blockiert }
                        Image(systemName: hatBlocker ? "exclamationmark.circle.fill" :
                                erledigte == gesamt ? "checkmark.circle.fill" : "play.circle.fill")
                            .foregroundStyle(hatBlocker ? .red : erledigte == gesamt ? .green : .yellow)
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private var alleEinsaetze: [Einsatz] {
        events.flatMap { event in
            (event.einsaetze as? Set<Einsatz>)?.sorted { ($0.start ?? .distantFuture) < ($1.start ?? .distantFuture) } ?? []
        }
    }

    private var alleBlocker: [Zuordnung] {
        let service = DispatcherService(context: viewContext)
        return service.offeneBlocker()
    }

    private func zuordnungenFuer(_ employee: Employee) -> [Zuordnung] {
        let service = DispatcherService(context: viewContext)
        return service.zuordnungen(fuer: employee)
    }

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

// MARK: - EinsatzKarteView

@available(iOS 17.0, *)
struct EinsatzKarteView: View {
    let einsatz: Einsatz
    let eskalation: EskalationsService

    private var verantwortlicherName: String {
        // Aus TheBrain holen weil wir nur die UUID haben
        guard let vID = einsatz.verantwortlicherID?.uuidString else { return "—" }
        let name: String? = TheBrain.shared.get("^USER.\(vID).name")
        return name ?? "?"
    }

    private var erledigte: Int {
        einsatz.schritteArray.filter {
            $0.schrittStatus == .erledigt || $0.schrittStatus == .abgenommen
        }.count
    }

    private var gesamt: Int {
        einsatz.schritteArray.count
    }

    private var fortschritt: Double {
        guard gesamt > 0 else { return 0 }
        return Double(erledigte) / Double(gesamt)
    }

    private var ampel: ZeitAmpel {
        eskalation.zeitAmpel(einsatz: einsatz)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Kopfzeile: Status + Name + Verantwortlicher
            HStack {
                Image(systemName: einsatz.status.sfSymbol)
                    .foregroundStyle(einsatz.status.color)
                Text(einsatz.name ?? "?")
                    .font(.subheadline.bold())
                Text("(\(verantwortlicherName))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                // Zeitampel
                if ampel != .gruen {
                    Image(systemName: ampel.sfSymbol)
                        .foregroundStyle(ampel == .rot ? .red : .yellow)
                        .font(.caption)
                }
            }

            // Fortschrittsbalken
            ProgressView(value: fortschritt)
                .tint(einsatz.status.color)

            // Fusszeile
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

                let blockerCount = einsatz.schritteArray.filter { $0.schrittStatus == .blockiert }.count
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

// MARK: - EinsatzErstellenSheet

@available(iOS 17.0, *)
struct EinsatzErstellenSheet: View {
    let event: Event
    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSession.self) private var session

    @FetchRequest(
        entity: Employee.entity(),
        sortDescriptors: [NSSortDescriptor(keyPath: \Employee.name, ascending: true)],
        predicate: NSPredicate(format: "isActive == YES")
    )
    private var mitarbeiter: FetchedResults<Employee>

    @State private var name: String = ""
    @State private var bereich: String = ""
    @State private var start: Date = Date()
    @State private var ende: Date = Date().addingTimeInterval(4 * 3600)
    @State private var verantwortlicher: Employee?

    var body: some View {
        NavigationStack {
            Form {
                Section("Einsatz") {
                    TextField("z.B. Mise en Place", text: $name)
                    TextField("Bereich (optional)", text: $bereich)
                }

                Section("Zeitfenster") {
                    DatePicker("Start", selection: $start, displayedComponents: [.date, .hourAndMinute])
                    DatePicker("Ende", selection: $ende, displayedComponents: [.date, .hourAndMinute])
                }

                Section("Verantwortlicher") {
                    ForEach(mitarbeiter) { ma in
                        Button {
                            verantwortlicher = ma
                        } label: {
                            HStack {
                                Text(ma.name ?? "?")
                                    .foregroundStyle(.primary)
                                Spacer()
                                if verantwortlicher?.id == ma.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.accent)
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
        let dispatcher = DispatcherService(context: viewContext)
        let userId = session.currentUserID?.uuidString ?? "SYSTEM"

        let einsatz = dispatcher.einsatzErstellen(
            event: event,
            name: name.trimmingCharacters(in: .whitespaces),
            bereich: bereich.isEmpty ? nil : bereich,
            start: start,
            ende: ende,
            verantwortlicher: verantwortlicher,
            dispatcherUserId: userId
        )

        _ = einsatz // suppress unused warning
        try? dispatcher.speichern()
        dismiss()
    }
}
