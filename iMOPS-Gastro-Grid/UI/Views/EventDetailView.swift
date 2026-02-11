// Views/EventDetailView.swift
// Paket 1 Phase A: Komplett CoreData-frei (Kernel statt CoreData-Entities).
import SwiftUI

// MARK: - Helpers: Extras JSON (Checkliste + Knowledge Pins)

struct EventExtrasPayload: Codable {
    var checklist: [EventChecklistItem] = []
    var pinnedProductIDs: [String] = []
    var pinnedLexikonCodes: [String] = []
}

struct EventChecklistItem: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var isDone: Bool = false
}

// MARK: - Filter fuer Jobs

enum JobFilter: String, CaseIterable, Identifiable {
    case open = "Offene Auftraege"
    case all = "Alle Auftraege"
    var id: String { rawValue }
}

// -------------------------------------------------------------
// MARK: - HAUPT VIEW: EventDetailView (Brain-backed)
// -------------------------------------------------------------
@available(iOS 17.0, *)
struct EventDetailView: View {
    let eventID: String

    @State private var event: KernelEvent?
    @State private var jobs: [KernelAuftrag] = []

    // Sheets
    @State private var showingEditSheet = false
    @State private var showingAddJobSheet = false
    @State private var showingKnowledgeSheet = false

    // Jobs Filter
    @State private var selectedJobFilter: JobFilter = .all

    // Extras (Checkliste + Pins)
    @State private var extras = EventExtrasPayload()

    // Neue Checklist-Eingabe
    @State private var newStepText: String = ""

    // Template-Management
    @State private var customTemplates: [CustomTemplate] = []
    @State private var showSaveTemplate = false
    @State private var saveTemplateName: String = ""
    @State private var showTemplateManager = false

    // MARK: Jobs: gefiltert + sortiert
    private var filteredJobs: [KernelAuftrag] {
        var result = jobs

        if selectedJobFilter == .open {
            result = result.filter { !$0.isCompleted }
        }

        return result.sorted { a, b in
            if a.isCompleted != b.isCompleted { return !a.isCompleted }
            return a.employeeName < b.employeeName
        }
    }

    // MARK: Checklist Progress
    private var checklistDoneCount: Int {
        extras.checklist.filter { $0.isDone }.count
    }
    private var checklistTotalCount: Int {
        extras.checklist.count
    }
    private var checklistProgress: Double {
        guard checklistTotalCount > 0 else { return 0 }
        return Double(checklistDoneCount) / Double(checklistTotalCount)
    }

    var body: some View {
        ScrollView {
            if let event = event {
                VStack(alignment: .leading, spacing: 18) {
                    meierScoreCard
                    headerCard(event)
                    checklistCard
                    jobsCard
                    knowledgeCard
                    Spacer(minLength: 8)
                }
                .padding()
            } else {
                Text("Event nicht gefunden")
                    .foregroundStyle(.secondary)
                    .padding()
            }
        }
        .navigationTitle(event?.titel ?? "Event")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button {
                    showingKnowledgeSheet = true
                } label: {
                    Image(systemName: "books.vertical")
                }

                Button("Bearbeiten") {
                    showingEditSheet = true
                }
            }
        }
        .onAppear { refresh() }
        .refreshable { refresh() }
        .sheet(isPresented: $showingEditSheet, onDismiss: { refresh() }) {
            if let event = event {
                EditEventView(event: event, onSaved: { refresh() })
            }
        }
        .sheet(isPresented: $showingAddJobSheet, onDismiss: { refresh() }) {
            AddJobView(eventID: eventID)
        }
        .sheet(isPresented: $showingKnowledgeSheet, onDismiss: { refresh() }) {
            KnowledgePinSheet(
                pinnedProductIDs: $extras.pinnedProductIDs,
                pinnedLexikonCodes: $extras.pinnedLexikonCodes,
                onSave: {
                    KernelEvent.saveExtras(id: eventID, extras)
                }
            )
        }
        .alert("Vorlage speichern", isPresented: $showSaveTemplate) {
            TextField("Name der Vorlage", text: $saveTemplateName)
            Button("Speichern") {
                let trimmed = saveTemplateName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                let steps = extras.checklist.map { $0.title }
                CustomTemplate.create(name: trimmed, steps: steps)
                customTemplates = CustomTemplate.loadAll()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die aktuelle Checkliste (\(extras.checklist.count) Schritte) wird als wiederverwendbare Vorlage gespeichert.")
        }
        .sheet(isPresented: $showTemplateManager, onDismiss: {
            customTemplates = CustomTemplate.loadAll()
        }) {
            TemplateManagerView()
        }
    }

    private func refresh() {
        event = KernelEvent.load(id: eventID)
        jobs = KernelAuftrag.loadForEvent(eventID: eventID)
        if let event = event {
            extras = event.extrasPayload
        }
        customTemplates = CustomTemplate.loadAll()
    }

    // MARK: - HEADER CARD
    private func headerCard(_ event: KernelEvent) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(event.titel)
                        .font(.title2.bold())

                    HStack(spacing: 10) {
                        if let nr = event.eventNumber, !nr.isEmpty {
                            Label(nr, systemImage: "number")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if let loc = event.location, !loc.isEmpty {
                            Label(loc, systemImage: "mappin.and.ellipse")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(Int(checklistProgress * 100))%")
                        .font(.headline.monospacedDigit())
                    Text("Checkliste")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                if let setup = event.setupTime {
                    timeRow(icon: "timer", title: "Setup", date: setup, color: .orange)
                }
                if let start = event.eventStartTime {
                    timeRow(icon: "calendar.day.timeline.leading", title: "Start", date: start, color: .accentColor)
                }
                if let end = event.eventEndTime {
                    timeRow(icon: "clock.badge.checkmark", title: "Ende", date: end, color: .green)
                }
                KernelEventTimelineBar(event: event)
            }

            if let notes = event.notes, !notes.isEmpty {
                Divider().opacity(0.4)
                Text(notes)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(4)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func timeRow(icon: String, title: String, date: Date, color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(color)
            Text("\(title):")
                .font(.footnote.weight(.semibold))
            Text(date, style: .date)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text("•")
                .foregroundStyle(.secondary)
            Text(date, style: .time)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - MEIER-SCORE CARD
    private var meierScoreCard: some View {
        let brain = TheBrain.shared
        let score = brain.meierScore
        let color: Color = score < 40 ? .green : (score < 70 ? .yellow : .red)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("JOSHUA-Matrix", systemImage: "brain.head.profile")
                    .font(.headline)
                Spacer()
                Text("\(score)%")
                    .font(.title.monospacedDigit().bold())
                    .foregroundStyle(color)
            }

            Gauge(value: Double(score), in: 0...100) {
                EmptyView()
            } currentValueLabel: {
                Text("Kognitive Last")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .gaugeStyle(.linearCapacity)
            .tint(color)

            let recent = Array(brain.scoreHistory.suffix(10))
            if recent.count > 1 {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach(recent) { point in
                        RoundedRectangle(cornerRadius: 2)
                            .fill(point.score < 40 ? Color.green : (point.score < 70 ? Color.yellow : Color.red))
                            .frame(width: 8, height: max(4, CGFloat(point.score) * 0.4))
                    }
                }
                .frame(height: 40)
            }

            let activeCount = filteredJobs.filter { !$0.isCompleted }.count
            Text("\(activeCount) aktive Auftraege im Kernel")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - CHECKLIST CARD
    private var checklistCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Schritte / Checkliste")
                    .font(.headline)
                Spacer()

                Menu {
                    // Standard-Vorlagen
                    Section("Standard-Vorlagen") {
                        ForEach(AuftragTemplate.allCases) { tpl in
                            Button("Vorlage: \(tpl.rawValue)") {
                                extras.checklist.append(contentsOf: tpl.steps.map { EventChecklistItem(title: $0) })
                                KernelEvent.saveExtras(id: eventID, extras)
                            }
                        }
                    }

                    // Eigene Vorlagen
                    if !customTemplates.isEmpty {
                        Section("Eigene Vorlagen") {
                            ForEach(customTemplates) { tpl in
                                Button {
                                    extras.checklist.append(contentsOf: tpl.steps.map { EventChecklistItem(title: $0) })
                                    KernelEvent.saveExtras(id: eventID, extras)
                                } label: {
                                    Label(tpl.name, systemImage: "star.fill")
                                }
                            }
                        }
                    }

                    Divider()

                    // Aktuelle Checkliste als Vorlage speichern
                    if !extras.checklist.isEmpty {
                        Button {
                            saveTemplateName = ""
                            showSaveTemplate = true
                        } label: {
                            Label("Als Vorlage speichern", systemImage: "square.and.arrow.down")
                        }
                    }

                    // Vorlagen verwalten
                    Button {
                        showTemplateManager = true
                    } label: {
                        Label("Vorlagen verwalten", systemImage: "list.bullet.rectangle")
                    }

                    Divider()

                    Button(role: .destructive) {
                        extras.checklist.removeAll()
                        KernelEvent.saveExtras(id: eventID, extras)
                    } label: {
                        Label("Checkliste leeren", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "wand.and.stars")
                }
            }

            HStack(spacing: 10) {
                TextField("Neuer Schritt...", text: $newStepText)
                    .textFieldStyle(.roundedBorder)

                Button {
                    addChecklistItem(title: newStepText)
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
                .disabled(newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            HStack {
                Text("\(checklistDoneCount)/\(checklistTotalCount) erledigt")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                ProgressView(value: checklistProgress)
                    .frame(width: 140)
            }

            if extras.checklist.isEmpty {
                Text("Noch keine Schritte.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
            } else {
                VStack(spacing: 8) {
                    ForEach(extras.checklist) { item in
                        checklistRow(item)
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func checklistRow(_ item: EventChecklistItem) -> some View {
        HStack(spacing: 12) {
            Button {
                toggleChecklist(itemID: item.id)
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
            }

            Text(item.title)
                .font(.body)
                .strikethrough(item.isDone)
                .foregroundStyle(item.isDone ? .secondary : .primary)

            Spacer()

            Button(role: .destructive) {
                deleteChecklist(itemID: item.id)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 10)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - JOBS CARD
    private var jobsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Auftraege (\(filteredJobs.count))")
                    .font(.headline)
                Spacer()

                Menu {
                    Picker("Filter Auftraege", selection: $selectedJobFilter) {
                        ForEach(JobFilter.allCases) { filter in
                            Text(filter.rawValue).tag(filter)
                        }
                    }
                } label: {
                    Image(systemName: "slider.horizontal.3")
                }

                Button {
                    showingAddJobSheet = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
            }

            if filteredJobs.isEmpty {
                Text("Keine Auftraege gefunden.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
            } else {
                VStack(spacing: 10) {
                    ForEach(filteredJobs) { job in
                        NavigationLink {
                            AuftragDetailView(jobID: job.id)
                        } label: {
                            AuftragRowView(auftrag: job) {
                                refresh()
                            }
                            .padding(12)
                            .background(Color(.systemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .shadow(radius: 1, y: 1)
                        }
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - KNOWLEDGE CARD (Kernel-native)
    private var knowledgeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Wissen (Pins)")
                    .font(.headline)
                Spacer()
                Button {
                    showingKnowledgeSheet = true
                } label: {
                    Label("Pin", systemImage: "pin.fill")
                        .labelStyle(.iconOnly)
                }
            }

            PinnedProductsSection(productIDs: extras.pinnedProductIDs)

            PinnedLexikonSection(codes: extras.pinnedLexikonCodes)

            Text("Tipp: Pinne Produkte und Lexikon-Eintraege fuer schnellen Zugriff.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 2)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Checklist Actions

    private func addChecklistItem(title: String) {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        extras.checklist.append(EventChecklistItem(title: t))
        newStepText = ""
        KernelEvent.saveExtras(id: eventID, extras)
    }

    private func toggleChecklist(itemID: String) {
        guard let idx = extras.checklist.firstIndex(where: { $0.id == itemID }) else { return }
        extras.checklist[idx].isDone.toggle()
        KernelEvent.saveExtras(id: eventID, extras)
    }

    private func deleteChecklist(itemID: String) {
        extras.checklist.removeAll { $0.id == itemID }
        KernelEvent.saveExtras(id: eventID, extras)
    }
}

// -------------------------------------------------------------
// MARK: - ZEIT-FORTSCHRITT (Brain-backed)
// -------------------------------------------------------------
@available(iOS 17.0, *)
struct KernelEventTimeProgress {
    let setupTime: Date?
    let eventEndTime: Date?

    var progressRatio: Double {
        guard let setupTime = setupTime, let endTime = eventEndTime, setupTime < endTime else { return 0.0 }
        let totalDuration = endTime.timeIntervalSince(setupTime)
        let elapsedTime = Date().timeIntervalSince(setupTime)
        return min(1.0, max(0.0, elapsedTime / totalDuration))
    }

    var statusText: String {
        guard let setupTime = setupTime, let endTime = eventEndTime else { return "Zeit unvollstaendig" }
        let now = Date()
        if now < setupTime { return "Geplant" }
        if now >= endTime { return "Beendet" }
        return "Im Gange (\(Int(progressRatio * 100))%)"
    }

    var progressColor: Color {
        let now = Date()
        if let setupTime = setupTime, now < setupTime { return .blue }
        return progressRatio >= 1.0 ? .green : .orange
    }
}

@available(iOS 17.0, *)
struct KernelEventTimelineBar: View {
    let event: KernelEvent
    @State private var now = Date()
    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private var progressData: KernelEventTimeProgress {
        KernelEventTimeProgress(setupTime: event.setupTime, eventEndTime: event.eventEndTime)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Event-Status: \(progressData.statusText)")
                .font(.caption)
                .foregroundColor(.secondary)
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(.systemGray5))
                        .frame(height: 10)
                    RoundedRectangle(cornerRadius: 6)
                        .fill(progressData.progressColor)
                        .frame(width: geometry.size.width * CGFloat(progressData.progressRatio), height: 10)
                        .animation(.linear, value: progressData.progressRatio)
                }
            }
            .frame(height: 10)
        }
        .onReceive(timer) { _ in now = Date() }
    }
}

// -------------------------------------------------------------
// MARK: - KNOWLEDGE SHEET & DETAILS (Kernel-native)
// -------------------------------------------------------------

struct KnowledgePinSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var pinnedProductIDs: [String]
    @Binding var pinnedLexikonCodes: [String]
    var onSave: () -> Void
    @State private var searchText: String = ""
    @State private var foundProducts: [KernelProduct] = []
    @State private var foundLexikon: [KernelLexikonEntry] = []

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                TextField("Suchen...", text: $searchText)
                    .textFieldStyle(.roundedBorder).padding(.horizontal)
                    .onChange(of: searchText) { runSearch() }

                List {
                    if !foundProducts.isEmpty {
                        Section("Produkte") {
                            ForEach(foundProducts) { p in
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(p.name.isEmpty ? "Produkt" : p.name)
                                        Text(p.kategorie).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button { pinProduct(p) } label: {
                                        Image(systemName: pinnedProductIDs.contains(p.id) ? "pin.fill" : "pin")
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    if !foundLexikon.isEmpty {
                        Section("Lexikon") {
                            ForEach(foundLexikon) { e in
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(e.name.isEmpty ? "Eintrag" : e.name)
                                        Text(e.kategorie).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button { pinLexikon(e) } label: {
                                        Image(systemName: pinnedLexikonCodes.contains(e.code) ? "pin.fill" : "pin")
                                    }.buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Wissen pinnen")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button("Schliessen") { onSave(); dismiss() } }
                ToolbarItem(placement: .navigationBarTrailing) { Button("Speichern") { onSave(); dismiss() } }
            }
            .onAppear { runSearch() }
        }
    }

    private func runSearch() {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            foundProducts = Array(KernelProduct.loadAll().prefix(20))
            foundLexikon = Array(KernelLexikonEntry.loadAll().prefix(20))
        } else {
            foundProducts = Array(KernelProduct.search(text: q, category: "Alle").prefix(20))
            foundLexikon = Array(KernelLexikonEntry.search(text: q, category: "Alle").prefix(20))
        }
    }

    private func pinProduct(_ p: KernelProduct) {
        if pinnedProductIDs.contains(p.id) { pinnedProductIDs.removeAll { $0 == p.id } } else { pinnedProductIDs.append(p.id) }
    }

    private func pinLexikon(_ e: KernelLexikonEntry) {
        if pinnedLexikonCodes.contains(e.code) { pinnedLexikonCodes.removeAll { $0 == e.code } } else { pinnedLexikonCodes.append(e.code) }
    }
}

private struct ProductPinnedDetailView: View {
    let product: KernelProduct
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading) {
                    Text(product.name).font(.title2.bold())
                    Text(product.kategorie).foregroundStyle(.secondary)
                }.padding().background(.ultraThinMaterial).clipShape(RoundedRectangle(cornerRadius: 16))

                if !product.beschreibung.isEmpty { infoCard(title: "Beschreibung", text: product.beschreibung) }
            }.padding()
        }
    }
    private func infoCard(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Text(text).foregroundStyle(.secondary)
        }.padding().background(Color(.secondarySystemBackground)).clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

private struct LexikonPinnedDetailView: View {
    let entry: KernelLexikonEntry
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading) {
                    Text(entry.name).font(.title2.bold())
                    Text(entry.kategorie).foregroundStyle(.secondary)
                }.padding().background(.ultraThinMaterial).clipShape(RoundedRectangle(cornerRadius: 16))

                if !entry.beschreibung.isEmpty { infoCard(title: "Beschreibung", text: entry.beschreibung) }
            }.padding()
        }
    }
    private func infoCard(title: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Text(text).foregroundStyle(.secondary)
        }.padding().background(Color(.secondarySystemBackground)).clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// -------------------------------------------------------------
// MARK: - Template Manager View
// -------------------------------------------------------------

@available(iOS 17.0, *)
struct TemplateManagerView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var templates: [CustomTemplate] = []
    @State private var editingTemplate: CustomTemplate?
    @State private var showDeleteConfirm = false
    @State private var templateToDelete: CustomTemplate?

    // Neue Vorlage erstellen
    @State private var showCreateSheet = false
    @State private var newName = ""
    @State private var newSteps: [String] = [""]

    var body: some View {
        NavigationStack {
            List {
                // Standard-Vorlagen (nur Anzeige)
                Section("Standard-Vorlagen") {
                    ForEach(AuftragTemplate.allCases) { tpl in
                        NavigationLink {
                            TemplatePreviewView(name: tpl.rawValue, steps: tpl.steps, isBuiltIn: true)
                        } label: {
                            HStack {
                                Image(systemName: "tray.full")
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tpl.rawValue)
                                        .font(.subheadline.bold())
                                    Text("\(tpl.steps.count) Schritte")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                // Eigene Vorlagen (editierbar)
                Section("Eigene Vorlagen") {
                    if templates.isEmpty {
                        HStack {
                            Spacer()
                            VStack(spacing: 8) {
                                Image(systemName: "star.slash")
                                    .font(.title2)
                                    .foregroundStyle(.secondary)
                                Text("Noch keine eigenen Vorlagen")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text("Erstelle eine neue Vorlage oder speichere eine bestehende Checkliste.")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .multilineTextAlignment(.center)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 12)
                    } else {
                        ForEach(templates) { tpl in
                            NavigationLink {
                                TemplateEditView(template: tpl, onSave: { loadTemplates() })
                            } label: {
                                HStack {
                                    Image(systemName: "star.fill")
                                        .foregroundStyle(.orange)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tpl.name)
                                            .font(.subheadline.bold())
                                        Text("\(tpl.steps.count) Schritte")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    templateToDelete = tpl
                                    showDeleteConfirm = true
                                } label: {
                                    Label("Loeschen", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Vorlagen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fertig") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showCreateSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .onAppear { loadTemplates() }
            .alert("Vorlage loeschen?", isPresented: $showDeleteConfirm) {
                Button("Loeschen", role: .destructive) {
                    if let tpl = templateToDelete {
                        CustomTemplate.delete(id: tpl.id)
                        loadTemplates()
                    }
                    templateToDelete = nil
                }
                Button("Abbrechen", role: .cancel) {
                    templateToDelete = nil
                }
            } message: {
                Text("Die Vorlage \"\(templateToDelete?.name ?? "")\" wird unwiderruflich geloescht.")
            }
            .sheet(isPresented: $showCreateSheet, onDismiss: { loadTemplates() }) {
                TemplateCreateView()
            }
        }
    }

    private func loadTemplates() {
        templates = CustomTemplate.loadAll()
    }
}

// MARK: - Template Preview (read-only fuer Standard-Vorlagen)

@available(iOS 17.0, *)
private struct TemplatePreviewView: View {
    let name: String
    let steps: [String]
    let isBuiltIn: Bool

    var body: some View {
        List {
            Section("Schritte (\(steps.count))") {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(spacing: 10) {
                        Text("\(index + 1).")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 24, alignment: .trailing)
                        Text(step)
                            .font(.subheadline)
                    }
                }
            }
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Template Edit (eigene Vorlagen bearbeiten)

@available(iOS 17.0, *)
private struct TemplateEditView: View {
    @State var template: CustomTemplate
    var onSave: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var editedName: String = ""
    @State private var editedSteps: [String] = []
    @State private var newStepText: String = ""

    var body: some View {
        List {
            Section("Name") {
                TextField("Vorlagenname", text: $editedName)
            }

            Section("Schritte (\(editedSteps.count))") {
                ForEach(Array(editedSteps.enumerated()), id: \.offset) { index, _ in
                    HStack(spacing: 10) {
                        Text("\(index + 1).")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 24, alignment: .trailing)
                        TextField("Schritt", text: $editedSteps[index])
                            .font(.subheadline)
                    }
                }
                .onDelete { offsets in
                    editedSteps.remove(atOffsets: offsets)
                }
                .onMove { from, to in
                    editedSteps.move(fromOffsets: from, toOffset: to)
                }

                HStack(spacing: 10) {
                    TextField("Neuer Schritt...", text: $newStepText)
                        .font(.subheadline)
                    Button {
                        let t = newStepText.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !t.isEmpty else { return }
                        editedSteps.append(t)
                        newStepText = ""
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                    .disabled(newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .navigationTitle("Vorlage bearbeiten")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Speichern") {
                    let trimmed = editedName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty, !editedSteps.isEmpty else { return }
                    var updated = template
                    updated.name = trimmed
                    updated.steps = editedSteps.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    updated.save()
                    onSave()
                    dismiss()
                }
                .disabled(editedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || editedSteps.isEmpty)
                .bold()
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                EditButton()
            }
        }
        .onAppear {
            editedName = template.name
            editedSteps = template.steps
        }
    }
}

// MARK: - Template Create (neue Vorlage von Grund auf)

@available(iOS 17.0, *)
private struct TemplateCreateView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var steps: [String] = []
    @State private var newStepText: String = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Name") {
                    TextField("z.B. Fruehstuecksbuffet Casino", text: $name)
                }

                Section("Schritte (\(steps.count))") {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, _ in
                        HStack(spacing: 10) {
                            Text("\(index + 1).")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 24, alignment: .trailing)
                            TextField("Schritt", text: $steps[index])
                                .font(.subheadline)
                        }
                    }
                    .onDelete { offsets in
                        steps.remove(atOffsets: offsets)
                    }
                    .onMove { from, to in
                        steps.move(fromOffsets: from, toOffset: to)
                    }

                    HStack(spacing: 10) {
                        TextField("Neuer Schritt...", text: $newStepText)
                            .font(.subheadline)
                        Button {
                            let t = newStepText.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !t.isEmpty else { return }
                            steps.append(t)
                            newStepText = ""
                        } label: {
                            Image(systemName: "plus.circle.fill")
                        }
                        .disabled(newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                if steps.isEmpty {
                    Section {
                        HStack {
                            Spacer()
                            VStack(spacing: 6) {
                                Image(systemName: "list.bullet.clipboard")
                                    .font(.title2)
                                    .foregroundStyle(.secondary)
                                Text("Fuege Schritte hinzu, die in der Vorlage enthalten sein sollen.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            .navigationTitle("Neue Vorlage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Erstellen") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let cleanSteps = steps.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                        guard !cleanSteps.isEmpty else { return }
                        CustomTemplate.create(name: trimmed, steps: cleanSteps)
                        dismiss()
                    }
                    .disabled(
                        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                        steps.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.isEmpty
                    )
                    .bold()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    EditButton()
                }
            }
        }
    }
}
