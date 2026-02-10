// Views/EditEventView.swift
// Paket 1 Phase B: Brain-backed (CoreData-frei)

import SwiftUI

@available(iOS 17.0, *)
struct EditEventView: View {
    @Environment(\.dismiss) var dismiss
    let eventID: String
    var onSaved: (() -> Void)?

    @State private var title: String
    @State private var notes: String
    @State private var eventNumber: String
    @State private var location: String
    @State private var setupTime: Date
    @State private var eventStartTime: Date
    @State private var eventEndTime: Date

    init(event: KernelEvent, onSaved: (() -> Void)? = nil) {
        self.eventID = event.id
        self.onSaved = onSaved
        _title = State(initialValue: event.titel)
        _notes = State(initialValue: event.notes ?? "")
        _eventNumber = State(initialValue: event.eventNumber ?? "")
        _location = State(initialValue: event.location ?? "")
        _setupTime = State(initialValue: event.setupTime ?? Date())
        _eventStartTime = State(initialValue: event.eventStartTime ?? Date())
        _eventEndTime = State(initialValue: event.eventEndTime ?? Date())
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
                }

                Section(header: Text("Zeitplan")) {
                    DatePicker("Setup Beginn", selection: $setupTime)
                    DatePicker("Event Start", selection: $eventStartTime)
                    DatePicker("Event Ende", selection: $eventEndTime)
                }
            }
            .navigationTitle("Event bearbeiten")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Speichern") {
                        saveChanges()
                    }
                    .disabled(title.isEmpty)
                }
            }
        }
    }

    private func saveChanges() {
        KernelEvent.update(
            id: eventID,
            titel: title,
            notes: notes,
            eventNumber: eventNumber,
            location: location,
            setupTime: setupTime,
            eventStartTime: eventStartTime,
            eventEndTime: eventEndTime
        )
        onSaved?()
        dismiss()
    }
}
