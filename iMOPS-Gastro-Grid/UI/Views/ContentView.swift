// Views/ContentView.swift
// Paket 1 Phase B: Brain-backed (CoreData-frei)

import SwiftUI

@available(iOS 17.0, *)
struct ContentView: View {
    @EnvironmentObject var eventListVM: EventListViewModel
    @State private var showAddEvent = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Kalender-Strip
                CalendarStripView(
                    selectedDate: $eventListVM.selectedDate,
                    eventDates: eventListVM.eventDateComponents
                )
                .onChange(of: eventListVM.selectedDate) { _, newValue in
                    eventListVM.applyDateFilter(date: newValue)
                }

                // Event Liste
                if eventListVM.events.isEmpty {
                    VStack(spacing: 16) {
                        Spacer()
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 48))
                            .foregroundStyle(.secondary)
                        if eventListVM.selectedDate != nil {
                            Text("Keine Events an diesem Tag")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                            Button {
                                eventListVM.selectedDate = nil
                            } label: {
                                Label("Alle Events anzeigen", systemImage: "calendar")
                            }
                            .buttonStyle(.bordered)
                        } else {
                            Text("Noch keine Events")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                            Text("Erstelle dein erstes Event, um loszulegen.")
                                .font(.subheadline)
                                .foregroundStyle(.tertiary)
                        }
                        Button {
                            showAddEvent = true
                        } label: {
                            Label("Event erstellen", systemImage: "plus")
                        }
                        .buttonStyle(.borderedProminent)
                        Spacer()
                    }
                } else {
                    EventListView(events: $eventListVM.events)
                }
            }
            .navigationTitle("Events")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddEvent = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddEvent) {
                AddEventView {
                    eventListVM.refresh()
                }
            }
            .onAppear {
                eventListVM.refresh()
            }
            .refreshable {
                eventListVM.refresh()
            }
        }
    }
}
