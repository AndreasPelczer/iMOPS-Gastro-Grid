// Views/EditJobView.swift
// Paket 1 Phase B: Brain-backed (CoreData-frei)

import SwiftUI

@available(iOS 17.0, *)
struct EditJobView: View {
    @Environment(\.dismiss) var dismiss
    let jobID: String
    var onSaved: (() -> Void)?

    let storageLocations = [
        "FischKuehlhaus", "Molkerei", "Fleisch", "Bereitstelle",
        "VorkuehlerFk", "TK OG", "TK Fingerfood", "TK Logistik Nord"
    ]
    let storageNotes = [
        "1/1 Schwarz", "1/1 Silber", "1/2 Schwarz", "1/2 Silber",
        "1/1 Silber 10er", "1/1 Silber 6,5 cm", "30cm 1/2 Silber 10,30"
    ]

    @State private var employeeName: String
    @State private var status: JobStatus
    @State private var storageLocation: String
    @State private var processingDetails: String
    @State private var isHotDelivery: Bool
    @State private var storageNote: String

    init(job: KernelAuftrag, onSaved: (() -> Void)? = nil) {
        self.jobID = job.id
        self.onSaved = onSaved
        _employeeName = State(initialValue: job.employeeName)
        _status = State(initialValue: job.status)
        _storageLocation = State(initialValue: job.storageLocation.isEmpty ? "FischKuehlhaus" : job.storageLocation)
        _processingDetails = State(initialValue: job.processingDetails)
        _isHotDelivery = State(initialValue: job.deliveryTemperature)
        _storageNote = State(initialValue: job.storageNote.isEmpty ? "1/1 Schwarz" : job.storageNote)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Zuweisung & Status")) {
                    TextField("Mitarbeitername", text: $employeeName)
                    Picker("Status", selection: $status) {
                        ForEach(JobStatus.allCases) { s in
                            Text(s.rawValue).tag(s)
                        }
                    }
                }

                Section(header: Text("Lagerung")) {
                    Picker("Lagerort", selection: $storageLocation) {
                        ForEach(storageLocations, id: \.self) { Text($0).tag($0) }
                    }
                    Picker("Lagerhinweis", selection: $storageNote) {
                        ForEach(storageNotes, id: \.self) { Text($0).tag($0) }
                    }
                }

                Section(header: Text("Aktionen")) {
                    Button(action: saveChanges) {
                        HStack {
                            Spacer()
                            Text("Aenderungen Speichern")
                                .bold()
                            Spacer()
                        }
                    }
                    .foregroundColor(.blue)

                    Button(action: { dismiss() }) {
                        HStack {
                            Spacer()
                            Text("Abbrechen")
                            Spacer()
                        }
                    }
                    .foregroundColor(.red)
                }
            }
            .navigationTitle("Auftrag bearbeiten")
        }
    }

    private func saveChanges() {
        KernelAuftrag.update(
            id: jobID,
            processingDetails: processingDetails,
            employeeName: employeeName,
            storageLocation: storageLocation,
            storageNote: storageNote,
            deliveryTemperature: isHotDelivery
        )
        KernelAuftrag.setStatus(id: jobID, status)
        onSaved?()
        dismiss()
    }
}
