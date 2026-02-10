// ViewModels/EventListViewModel.swift
// Paket 1 Phase B: Brain-backed statt NSFetchedResultsController

import Foundation
import SwiftUI

// MARK: - EventFilter ENUM

enum EventFilter: String, CaseIterable, Identifiable {
    case upcoming = "Bevorstehend"
    case past = "Vergangen"
    case all = "Alle"

    var id: String { self.rawValue }
}

// MARK: - EventListViewModel CLASS (Brain-backed)

@available(iOS 17.0, *)
class EventListViewModel: ObservableObject {

    @Published var events: [KernelEvent] = []

    init() {
        refresh()
    }

    /// Legacy init fuer Kompatibilitaet (context wird ignoriert)
    convenience init(context: Any) {
        self.init()
    }

    // MARK: - Refresh from Brain

    func refresh() {
        events = prioritizeEvents(KernelEvent.loadAll())
    }

    // MARK: - Filter Logik

    func applyFilter(filter: EventFilter) {
        let now = Date()
        var allEvents = KernelEvent.loadAll()

        switch filter {
        case .upcoming:
            allEvents = allEvents.filter { ($0.eventStartTime ?? .distantPast) >= now }
        case .past:
            allEvents = allEvents.filter { ($0.eventStartTime ?? .distantPast) < now }
        case .all:
            break
        }

        events = prioritizeEvents(allEvents)
    }

    // MARK: - Priorisierungslogik

    private func prioritizeEvents(_ fetchedEvents: [KernelEvent]) -> [KernelEvent] {
        fetchedEvents.sorted { eventA, eventB in
            let isActiveA = eventA.hasActiveJobs()
            let isActiveB = eventB.hasActiveJobs()

            if isActiveA != isActiveB {
                return isActiveA
            }
            return (eventA.eventStartTime ?? Date()) < (eventB.eventStartTime ?? Date())
        }
    }

    // MARK: - CRUD

    func deleteEvents(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                let event = events[index]
                for job in event.loadJobs() {
                    KernelAuftrag.delete(id: job.id)
                }
                KernelEvent.delete(id: event.id)
            }
            events.remove(atOffsets: offsets)
        }
    }
}
