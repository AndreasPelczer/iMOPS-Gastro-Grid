// ViewModels/EventListViewModel.swift
// Paket 1 Phase B: Brain-backed statt NSFetchedResultsController

import Foundation
import SwiftUI

// MARK: - EventFilter ENUM (Legacy, kept for compatibility)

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
    @Published var selectedDate: Date?

    private let calendar = Calendar.current

    init() {
        refresh()
    }

    /// Legacy init fuer Kompatibilitaet (context wird ignoriert)
    convenience init(context: Any) {
        self.init()
    }

    // MARK: - Refresh from Brain

    func refresh() {
        applyDateFilter(date: selectedDate)
    }

    // MARK: - Kalender: Datums-Filter

    func applyDateFilter(date: Date?) {
        selectedDate = date
        var allEvents = KernelEvent.loadAll()

        if let date {
            let dayStart = calendar.startOfDay(for: date)
            let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart)!

            allEvents = allEvents.filter { event in
                let start = event.setupTime ?? event.eventStartTime ?? .distantFuture
                let end = event.eventEndTime ?? event.eventStartTime ?? start
                // Event erscheint an einem Tag wenn es sich mit dem Tag ueberschneidet
                return start < dayEnd && end >= dayStart
            }
        }

        events = prioritizeEvents(allEvents)
    }

    // MARK: - Kalender: Event-Dates fuer Dots

    var eventDateComponents: Set<DateComponents> {
        let allEvents = KernelEvent.loadAll()
        var comps = Set<DateComponents>()

        for event in allEvents {
            let start = event.setupTime ?? event.eventStartTime
            let end = event.eventEndTime ?? event.eventStartTime ?? start

            guard let s = start else { continue }
            let e = end ?? s

            let startDay = calendar.startOfDay(for: s)
            let endDay = calendar.startOfDay(for: e)

            var current = startDay
            while current <= endDay {
                comps.insert(calendar.dateComponents([.year, .month, .day], from: current))
                guard let next = calendar.date(byAdding: .day, value: 1, to: current) else { break }
                current = next
            }
        }

        return comps
    }

    // MARK: - Legacy Filter Logik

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
