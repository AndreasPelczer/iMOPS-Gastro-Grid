// Views/AddEventView.swift
// Paket 1 Phase B: Brain-backed (CoreData-frei)

import SwiftUI

@available(iOS 17.0, *)
struct AddEventView: View {
    @Environment(\.dismiss) var dismiss
    var onCreated: (() -> Void)?

    private static func nextFullHour() -> Date {
        let calendar = Calendar.current
        var components = calendar.dateComponents([.year, .month, .day, .hour], from: Date())
        if let currentHour = components.hour {
            components.hour = currentHour + 1
        }
        return calendar.date(from: components) ?? Date()
    }

    @State private var title: String = ""
    @State private var notes: String = ""
    @State private var eventNumber: String = ""
    @State private var location: String = ""
    @State private var eventStartTime: Date = nextFullHour()
    @State private var setupTime: Date = nextFullHour().addingTimeInterval(-3600)
    @State private var eventEndTime: Date = nextFullHour().addingTimeInterval(3600 * 3)

    init(onCreated: (() -> Void)? = nil) {
        self.onCreated = onCreated
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Hauptdetails")) {
                    TextField("Titel", text: $title)
                    TextField("Eventnummer", text: $eventNumber)
                    TextField("Veranstaltungsort (Location)", text: $location)
                }

                Section(header: Text("Notizen")) {
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                        .border(Color.gray.opacity(0.3), width: 1)
                        .cornerRadius(5)
                }

                Section(header: Text("Zeitplan")) {
                    DatePicker("Setup Beginn", selection: $setupTime, displayedComponents: [.date, .hourAndMinute])
                    DatePicker("Event Start", selection: $eventStartTime, displayedComponents: [.date, .hourAndMinute])
                    DatePicker("Event Ende", selection: $eventEndTime, displayedComponents: [.date, .hourAndMinute])
                }
            }
            .navigationTitle("Neues Event erstellen")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Speichern") {
                        saveEvent()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }

    private func saveEvent() {
        KernelEvent.create(
            titel: title.trimmingCharacters(in: .whitespacesAndNewlines),
            notes: notes,
            eventNumber: eventNumber,
            location: location,
            setupTime: setupTime,
            eventStartTime: eventStartTime,
            eventEndTime: eventEndTime
        )
        onCreated?()
        dismiss()
    }
}
