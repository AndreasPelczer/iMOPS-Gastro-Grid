//
//  VerantwortungsUebergabeView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.5: Verantwortungsuebergabe
//
//  Ein Event hat IMMER genau einen Verantwortlichen.
//  Uebergabe = explizite Aktion mit Stand-Uebersicht + Notiz + Audit-Trail.
//

import SwiftUI
import CoreData

@available(iOS 17.0, *)
struct VerantwortungsUebergabeView: View {
    let einsatz: Einsatz
    let vonEmployee: Employee
    let onComplete: () -> Void

    @Environment(\.managedObjectContext) private var viewContext
    @Environment(\.dismiss) private var dismiss
    @Environment(AppSession.self) private var session

    @FetchRequest private var verfuegbareMitarbeiter: FetchedResults<Employee>

    @State private var ausgewaehlt: Employee?
    @State private var notiz: String = ""

    init(einsatz: Einsatz, vonEmployee: Employee, onComplete: @escaping () -> Void) {
        self.einsatz = einsatz
        self.vonEmployee = vonEmployee
        self.onComplete = onComplete

        _verfuegbareMitarbeiter = FetchRequest(
            entity: Employee.entity(),
            sortDescriptors: [NSSortDescriptor(keyPath: \Employee.name, ascending: true)],
            predicate: NSPredicate(format: "isActive == YES AND id != %@", vonEmployee.id! as CVarArg)
        )
    }

    // MARK: - Computed

    private var erledigteSchritte: Int {
        einsatz.schritteArray.filter {
            $0.schrittStatus == .erledigt || $0.schrittStatus == .abgenommen
        }.count
    }

    private var gesamtSchritte: Int {
        einsatz.schritteArray.count
    }

    private var offeneBlocker: Int {
        einsatz.schritteArray.filter { $0.schrittStatus == .blockiert }.count
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            Form {
                standSection
                zielSection
                notizSection
            }
            .navigationTitle("Verantwortung uebergeben")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uebergeben") { uebergeben() }
                        .disabled(ausgewaehlt == nil)
                        .bold()
                }
            }
        }
    }

    // MARK: - Sections

    private var standSection: some View {
        Section {
            LabeledContent("Einsatz", value: einsatz.name ?? "?")
            LabeledContent("Von", value: vonEmployee.name ?? "?")
            LabeledContent("Stand") {
                Text("\(erledigteSchritte)/\(gesamtSchritte) Schritte erledigt")
            }
            if offeneBlocker > 0 {
                LabeledContent("Blocker") {
                    Label("\(offeneBlocker)", systemImage: "exclamationmark.circle.fill")
                        .foregroundStyle(.red)
                }
            }
        } header: {
            Text("Aktueller Stand")
        }
    }

    private var zielSection: some View {
        Section {
            if verfuegbareMitarbeiter.isEmpty {
                Text("Keine weiteren Mitarbeiter verfuegbar")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(verfuegbareMitarbeiter) { emp in
                    Button {
                        ausgewaehlt = emp
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(emp.name ?? "?")
                                    .foregroundStyle(.primary)
                                Text(emp.phase7Rolle.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if ausgewaehlt?.id == emp.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.accent)
                            }
                        }
                    }
                }
            }
        } header: {
            Text("An wen uebergeben?")
        }
    }

    private var notizSection: some View {
        Section {
            TextField("z.B. Suppe koechelt, Fleisch kommt um 10:00", text: $notiz, axis: .vertical)
                .lineLimit(3...6)
        } header: {
            Text("Uebergabe-Notiz")
        }
    }

    // MARK: - Uebergabe

    private func uebergeben() {
        guard let ziel = ausgewaehlt else { return }
        let userId = session.currentUserID?.uuidString ?? "?"
        let brain = TheBrain.shared

        // Verantwortlichen aendern
        let dispatcher = DispatcherService(context: viewContext)
        dispatcher.verantwortlichenSetzen(
            einsatz: einsatz,
            employee: ziel,
            dispatcherUserId: userId
        )

        // Audit-Trail: Uebergabe mit Kontext
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let uid = einsatz.id?.uuidString ?? "?"

        brain.set("^EINSATZ.\(uid).verantwortung.\(timestamp).von", vonEmployee.id?.uuidString ?? "?")
        brain.set("^EINSATZ.\(uid).verantwortung.\(timestamp).an", ziel.id?.uuidString ?? "?")
        brain.set("^EINSATZ.\(uid).verantwortung.\(timestamp).offeneSchritte", gesamtSchritte - erledigteSchritte)
        brain.set("^EINSATZ.\(uid).verantwortung.\(timestamp).blocker", offeneBlocker)
        if !notiz.isEmpty {
            brain.set("^EINSATZ.\(uid).verantwortung.\(timestamp).notiz", notiz)
        }

        brain.auditTrail?.log(
            action: "VERANTWORTUNG_UEBERGEBEN",
            userId: userId,
            details: "Einsatz: \(einsatz.name ?? "?"), Von: \(vonEmployee.name ?? "?") → An: \(ziel.name ?? "?"), Stand: \(erledigteSchritte)/\(gesamtSchritte), Blocker: \(offeneBlocker)\(notiz.isEmpty ? "" : ", Notiz: \(notiz)")",
            actorType: "user",
            objectType: "Einsatz",
            objectId: einsatz.id?.uuidString,
            result: "OK"
        )

        try? dispatcher.speichern()

        dismiss()
        onComplete()
    }
}
