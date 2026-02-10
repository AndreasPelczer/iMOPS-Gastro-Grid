//
//  VerantwortungsUebergabeView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 8: Verantwortungsuebergabe — Kernel-native
//
//  Ein Einsatz hat IMMER genau einen Verantwortlichen.
//  Uebergabe = explizite Aktion mit Stand-Uebersicht + Notiz + Audit-Trail.
//
//  Paket 1 Phase A: CoreData-frei (KernelEmployee statt @FetchRequest)
//

import SwiftUI

@available(iOS 17.0, *)
struct VerantwortungsUebergabeView: View {
    let einsatzID: String
    let vonEmployeeID: String
    let onComplete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSession.self) private var session

    @State private var alleMitarbeiter: [KernelEmployee] = []
    @State private var ausgewaehlt: KernelEmployee?
    @State private var notiz: String = ""

    // MARK: - Computed

    private var einsatz: KernelEinsatz? { KernelEinsatz.load(id: einsatzID) }

    private var verfuegbare: [KernelEmployee] {
        alleMitarbeiter.filter { $0.id != vonEmployeeID }
    }

    private var vonName: String {
        TheBrain.shared.get("^USER.\(vonEmployeeID).name") ?? "?"
    }

    private var schritte: [KernelArbeitsschritt] { einsatz?.schritte ?? [] }

    private var erledigteSchritte: Int {
        schritte.filter { $0.status == .erledigt || $0.status == .abgenommen }.count
    }

    private var gesamtSchritte: Int { schritte.count }

    private var offeneBlocker: Int {
        schritte.filter { $0.status == .blockiert }.count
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
            .onAppear {
                alleMitarbeiter = KernelEmployee.loadActive()
            }
        }
    }

    // MARK: - Sections

    private var standSection: some View {
        Section {
            LabeledContent("Einsatz", value: einsatz?.name ?? "?")
            LabeledContent("Von", value: vonName)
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
            if verfuegbare.isEmpty {
                Text("Keine weiteren Mitarbeiter verfuegbar")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(verfuegbare) { emp in
                    Button {
                        ausgewaehlt = emp
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(emp.name)
                                    .foregroundStyle(.primary)
                                Text(emp.rolle.displayName)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if ausgewaehlt?.id == emp.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.accentColor)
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
        let zielID = ziel.id
        let userId = session.currentUserID?.uuidString ?? "?"
        let brain = TheBrain.shared

        let dispatcher = KernelDispatcherService()
        dispatcher.verantwortlichenSetzen(
            einsatzID: einsatzID,
            employeeID: zielID,
            dispatcherUserId: userId
        )

        // Audit-Trail: Uebergabe mit Kontext
        let timestamp = ISO8601DateFormatter().string(from: Date())

        brain.set("^EINSATZ.\(einsatzID).verantwortung.\(timestamp).von", vonEmployeeID)
        brain.set("^EINSATZ.\(einsatzID).verantwortung.\(timestamp).an", zielID)
        brain.set("^EINSATZ.\(einsatzID).verantwortung.\(timestamp).offeneSchritte", gesamtSchritte - erledigteSchritte)
        brain.set("^EINSATZ.\(einsatzID).verantwortung.\(timestamp).blocker", offeneBlocker)
        if !notiz.isEmpty {
            brain.set("^EINSATZ.\(einsatzID).verantwortung.\(timestamp).notiz", notiz)
        }

        brain.auditTrail?.log(
            action: "VERANTWORTUNG_UEBERGEBEN",
            userId: userId,
            details: "Einsatz: \(einsatz?.name ?? "?"), Von: \(vonName) → An: \(ziel.name), Stand: \(erledigteSchritte)/\(gesamtSchritte), Blocker: \(offeneBlocker)\(notiz.isEmpty ? "" : ", Notiz: \(notiz)")",
            actorType: "user",
            objectType: "Einsatz",
            objectId: einsatzID,
            result: "OK"
        )

        dismiss()
        onComplete()
    }
}
