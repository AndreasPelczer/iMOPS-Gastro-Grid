// Views/EventListView.swift
// Paket 1 Phase B: Brain-backed (CoreData-frei)

import SwiftUI

@available(iOS 17.0, *)
struct EventListView: View {
    @Binding var events: [KernelEvent]

    var body: some View {
        List {
            ForEach(events) { event in
                NavigationLink(destination: EventDetailView(eventID: event.id)) {
                    EventRowView(event: event)
                }
            }
        }
        .listStyle(.plain)
    }
}
