// Views/ContentView.swift
// Paket 1 Phase B: Brain-backed (CoreData-frei)

import SwiftUI

@available(iOS 17.0, *)
struct ContentView: View {
    @EnvironmentObject var eventListVM: EventListViewModel
    @State private var selectedFilter: EventFilter = .all
    @State private var showAddEvent = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Filter Picker
                Picker("Filter", selection: $selectedFilter) {
                    ForEach(EventFilter.allCases) { filter in
                        Text(filter.rawValue).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 8)
                .onChange(of: selectedFilter) { _, _ in
                    eventListVM.applyFilter(filter: selectedFilter)
                }

                // Event Liste
                if eventListVM.events.isEmpty {
                    VStack(spacing: 16) {
                        Spacer()
                        Image(systemName: "calendar.badge.plus")
                            .font(.system(size: 48))
                            .foregroundStyle(.secondary)
                        Text("Noch keine Events")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                        Text("Erstelle dein erstes Event, um loszulegen.")
                            .font(.subheadline)
                            .foregroundStyle(.tertiary)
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
                eventListVM.applyFilter(filter: selectedFilter)
            }
            .refreshable {
                eventListVM.applyFilter(filter: selectedFilter)
            }
        }
    }
}
