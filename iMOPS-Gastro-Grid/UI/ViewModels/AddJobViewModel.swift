// ViewModels/AddJobViewModel.swift
// Paket 1 Phase B: Brain-backed statt CoreData

import Foundation
import Observation

@available(iOS 17.0, *)
@Observable
final class AddJobViewModel {
    let eventID: String

    // MARK: - Zettelkopf (oben am Papier)
    var orderNumber: String = ""
    var station: String = ""
    var deadline: Date = Date()
    var hasDeadline: Bool = true
    var persons: Int = 0

    // MARK: - Zuweisung (optional)
    var employeeName: String = ""

    // MARK: - Status
    var jobStatus: JobStatus = .pending

    // MARK: - Zettel-Body
    var taskSummary: String = ""

    // Produktionspositionen
    var lineItems: [AuftragLineItem] = []

    // MARK: - Behaelter / Lager
    var storageLocation: String
    var storageNote: String
    var isHotDelivery: Bool = false

    let storageLocations = [
        "FischKuehlhaus", "Molkerei", "Fleisch", "Bereitstelle",
        "VorkuehlerFk", "TK OG", "TK Fingerfood", "TK Logistik Nord"
    ]
    let storageNotes = [
        "1/1 Schwarz", "1/1 Silber", "1/2 Schwarz", "1/2 Silber",
        "1/1 Silber 10er", "1/1 Silber 6,5 cm", "30cm 1/2 Silber 10,30"
    ]

    // MARK: - SOP Template
    var trainingMode: Bool = false
    var selectedTemplate: AuftragTemplate? = nil

    init(eventID: String) {
        self.eventID = eventID
        self.storageLocation = storageLocations.first ?? ""
        self.storageNote = storageNotes.first ?? ""
    }

    // MARK: - Helpers
    func addLineItem() {
        lineItems.append(AuftragLineItem(title: ""))
    }

    func removeLineItem(_ item: AuftragLineItem) {
        lineItems.removeAll { $0.id == item.id }
    }

    var isSaveButtonDisabled: Bool {
        taskSummary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Save (Brain-native)
    func saveNewJob() -> Bool {
        var extras = AuftragExtrasPayload()
        extras.trainingMode = trainingMode
        extras.orderNumber = orderNumber
        extras.station = station
        extras.persons = persons
        extras.deadline = hasDeadline ? deadline : nil
        extras.lineItems = lineItems.filter {
            !$0.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        if let tpl = selectedTemplate {
            extras.checklist = tpl.steps.map { AuftragChecklistItem(title: $0) }
        }

        let extrasJSON = extras.toJSONString()

        KernelAuftrag.create(
            eventID: eventID,
            processingDetails: taskSummary.trimmingCharacters(in: .whitespacesAndNewlines),
            employeeName: employeeName,
            storageLocation: storageLocation,
            storageNote: storageNote,
            deliveryTemperature: isHotDelivery,
            status: jobStatus,
            extras: extrasJSON
        )

        return true
    }
}
