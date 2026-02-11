// Views/EventListView.swift
// Paket 1 Phase B: Brain-backed (CoreData-frei)

import SwiftUI

@available(iOS 17.0, *)
struct EventListView: View {
    @Binding var events: [KernelEvent]

    @State private var eventToDelete: KernelEvent?
    @State private var showDeleteConfirm = false

    var body: some View {
        List {
            ForEach(events) { event in
                NavigationLink(destination: EventDetailView(eventID: event.id)) {
                    EventRowView(event: event)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button(role: .destructive) {
                        eventToDelete = event
                        showDeleteConfirm = true
                    } label: {
                        Label("Loeschen", systemImage: "trash")
                    }
                }
                .contextMenu {
                    Button(role: .destructive) {
                        eventToDelete = event
                        showDeleteConfirm = true
                    } label: {
                        Label("Event loeschen", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.plain)
        .alert("Event loeschen?", isPresented: $showDeleteConfirm) {
            Button("Loeschen", role: .destructive) {
                if let event = eventToDelete {
                    KernelEvent.deleteWithCascade(id: event.id)
                    events.removeAll { $0.id == event.id }
                }
                eventToDelete = nil
            }
            Button("Abbrechen", role: .cancel) {
                eventToDelete = nil
            }
        } message: {
            Text("Alle zugehoerigen Einsaetze, Schritte und Zuordnungen werden ebenfalls geloescht.")
        }
    }
}
