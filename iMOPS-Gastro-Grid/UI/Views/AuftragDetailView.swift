// Views/AuftragDetailView.swift
// Paket 1 Phase A: Komplett CoreData-frei (Kernel statt CDProduct/CDLexikonEntry).

import SwiftUI

// MARK: - Master = AuftragExtrasPayload
typealias JobExtrasPayload = AuftragExtrasPayload

// MARK: - AuftragDetailView
@available(iOS 17.0, *)
struct AuftragDetailView: View {
    let jobID: String

    @State private var job: KernelAuftrag?
    @State private var isCompleted: Bool = false
    @State private var extras = JobExtrasPayload()
    @State private var newStepText: String = ""
    @State private var showingKnowledgeSheet = false

    private var doneCount: Int { extras.checklist.filter { $0.isDone }.count }
    private var totalCount: Int { extras.checklist.count }
    private var progress: Double { totalCount == 0 ? 0 : Double(doneCount) / Double(totalCount) }

    /// "Wo bin ich gerade?" -> erster nicht erledigter Schritt
    private var nextOpenStepTitle: String? {
        extras.checklist.first(where: { !$0.isDone })?.title
    }

    /// Zettel-Headline: Was ist zu tun?
    private var whatToDoText: String {
        if let j = job, !j.processingDetails.isEmpty { return j.processingDetails }
        if let first = extras.lineItems.first?.title, !first.isEmpty { return first }
        return "Auftrag"
    }

    var body: some View {
        Group {
            if job != nil {
                mainContent
            } else {
                ProgressView("Lade Auftrag...")
            }
        }
        .onAppear { refresh() }
    }

    private var mainContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                jetztCard
                productionListCard
                headerCard
                modeCard
                checklistCard
                knowledgeCard
                allergenBanner
                Spacer(minLength: 8)
            }
            .padding()
        }
        .navigationTitle(whatToDoText)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showingKnowledgeSheet = true } label: {
                    Image(systemName: "books.vertical")
                }
            }
        }
        .sheet(isPresented: $showingKnowledgeSheet) {
            KnowledgePinSheet(
                pinnedProductIDs: $extras.pinnedProductIDs,
                pinnedLexikonCodes: $extras.pinnedLexikonCodes,
                onSave: {
                    saveExtras(extras)
                    recalcAllergens()
                }
            )
        }
    }

    private func refresh() {
        job = KernelAuftrag.load(id: jobID)
        if let j = job {
            isCompleted = j.isCompleted
            extras = loadExtras()
        }
    }

    // MARK: - UI Cards

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(isCompleted ? "Fertig" : "Offen",
                      systemImage: isCompleted ? "checkmark.seal.fill" : "clock")
                .font(.footnote)
                .foregroundStyle(.secondary)

                Spacer()

                Text("\(doneCount)/\(totalCount)")
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            ProgressView(value: progress)

            Text("Pins: \(extras.pinnedProductIDs.count + extras.pinnedLexikonCodes.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var jetztCard: some View {
        VStack(alignment: .leading, spacing: 12) {

            Text("JETZT")
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(whatToDoText)
                .font(.title2.weight(.bold))
                .lineLimit(3)

            // Ausbildungsmodus: naechster Schritt
            if extras.trainingMode,
               let next = nextOpenStepTitle,
               !isCompleted {

                HStack(spacing: 6) {
                    Image(systemName: "arrow.right.circle.fill")
                    Text(next)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            }
        }
        .padding(16)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 10) {

            // 1) Was ist zu tun?
            Text(whatToDoText)
                .font(.title2.bold())
                .lineLimit(3)

            // 2) Zettel-Kopf: Nummer / Ort / Zeit / Personen (nur wenn vorhanden)
            HStack(spacing: 10) {
                if !extras.orderNumber.isEmpty {
                    Label(extras.orderNumber, systemImage: "number")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if !extras.station.isEmpty {
                    Label(extras.station, systemImage: "mappin.and.ellipse")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 12) {
                if let deadline = extras.deadline {
                    Label(deadline.formatted(date: .omitted, time: .shortened), systemImage: "clock")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if extras.persons > 0 {
                    Label("\(extras.persons) Pers.", systemImage: "person.2")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let j = job, !j.employeeName.isEmpty {
                    Label(j.employeeName, systemImage: "person.fill")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            // 3) Ausbildungsmodus "Jetzt" Hinweis
            if extras.trainingMode, let next = nextOpenStepTitle, !isCompleted {
                Text("Jetzt: \(next)")
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, 2)
            }
        }
        .padding()
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var modeCard: some View {
        HStack {
            Text(extras.trainingMode ? "Ausbildung" : "Profi")
                .font(.headline)

            Spacer()

            Toggle("", isOn: Binding(
                get: { extras.trainingMode },
                set: { extras.trainingMode = $0; saveExtras(extras) }
            ))
            .labelsHidden()
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var productionListCard: some View {
        VStack(alignment: .leading, spacing: 12) {

            HStack {
                Text("Produktionsliste")
                    .font(.headline)

                Spacer()

                // Mini-Info wie viele Positionen
                Text("\(extras.lineItems.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            if extras.lineItems.isEmpty {
                Text("Keine Positionen hinterlegt (wie auf dem Zettel).")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 10) {
                    ForEach(extras.lineItems) { item in
                        VStack(alignment: .leading, spacing: 6) {

                            // Titel
                            Text(item.title)
                                .font(.body.weight(.semibold))

                            // Menge/Einheit (nur wenn vorhanden)
                            if !(item.amount.isEmpty && item.unit.isEmpty) {
                                Text("\(item.amount) \(item.unit)".trimmingCharacters(in: .whitespaces))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            // Notiz (nur wenn vorhanden)
                            if !item.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                Text(item.note)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 2)
                            }
                        }
                        .padding(10)
                        .background(.thinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var checklistCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("MEP / Schritte / SOP").font(.headline)
                Spacer()

                    Menu {
                        ForEach(AuftragTemplate.allCases) { tpl in
                            Button("Vorlage: \(tpl.rawValue)") {
                                applyTemplate(tpl, mode: .append)
                            }
                        }

                        Divider()

                        Button {
                            applyPostenBesetzenTemplate()
                        } label: {
                            Label("Posten besetzen", systemImage: "person.badge.plus")
                        }

                        Divider()

                        Button(role: .destructive) {
                            extras.checklist.removeAll()
                            updateIsCompleted(false)
                            saveExtras(extras)
                        } label: {
                            Label("Leeren", systemImage: "trash")
                        }

                    } label: {
                        Image(systemName: "wand.and.stars")
                    }
            }

            if extras.trainingMode {
                HStack(spacing: 10) {
                    TextField("Neuer Schritt...", text: $newStepText)
                        .textFieldStyle(.roundedBorder)

                    Button { addStep(newStepText) } label: {
                        Image(systemName: "plus.circle.fill").font(.title3)
                    }
                    .disabled(newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }

                if extras.checklist.isEmpty {
                    Text("Noch keine Schritte. Nutze eine Vorlage oder fuege Schritte hinzu.")
                        .foregroundStyle(.secondary)
                        .font(.subheadline)
                } else {
                    VStack(spacing: 8) {
                        ForEach(extras.checklist) { item in
                            trainingStepRow(item)
                        }
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Button { markJobCompleted() } label: {
                        Label(isCompleted ? "Auftrag ist fertig" : "Auftrag fertig",
                              systemImage: isCompleted ? "checkmark.seal.fill" : "checkmark.circle.fill")
                            .font(.headline)
                    }
                    .buttonStyle(.borderedProminent)

                    Button(role: .destructive) { resetCompletion() } label: {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(!isCompleted)
                }

                if extras.checklist.isEmpty {
                    Text("Keine SOP hinterlegt.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                } else {
                    DisclosureGroup("SOP anzeigen (\(extras.checklist.count))") {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(extras.checklist) { item in
                                proStepRow(item)
                            }
                        }
                        .padding(.top, 6)
                    }
                    .padding(.top, 6)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func trainingStepRow(_ item: AuftragChecklistItem) -> some View {
        HStack(spacing: 12) {
            Button { toggleStep(item.id) } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
            }

            Text(item.title)
                .strikethrough(item.isDone)
                .foregroundStyle(item.isDone ? .secondary : .primary)

            Spacer()

            Button(role: .destructive) { deleteStep(item.id) } label: {
                Image(systemName: "trash").foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func proStepRow(_ item: AuftragChecklistItem) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "text.badge.checkmark")
                .foregroundStyle(.secondary)
            Text(item.title)
            Spacer()
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .background(.thinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var knowledgeCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Wissen (pro Auftrag)").font(.headline)
                Spacer()
                Button { showingKnowledgeSheet = true } label: {
                    Image(systemName: "pin.fill")
                }
            }

            PinnedProductsSection(productIDs: extras.pinnedProductIDs)

            PinnedLexikonSection(codes: extras.pinnedLexikonCodes)

            Text("Pins sind Quick-Links (Produkte/Lexikon), die zur SOP gehoeren.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Allergen-Banner (Phase 3: ChefIQ PINS)

    @ViewBuilder
    private var allergenBanner: some View {
        if !extras.allergenSummary.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Label("ALLERGEN-CHECK", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(.red)

                AllergenBadgeView(allergenCodes: extras.allergenSummary.joined(separator: ","))

                if let n = extras.nutritionSnapshot {
                    HStack(spacing: 12) {
                        if !n.beValue.isEmpty {
                            Label("BE: \(n.beValue)", systemImage: "chart.bar")
                                .font(.caption)
                        }
                        if !n.calories.isEmpty {
                            Label("\(n.calories) kcal", systemImage: "flame")
                                .font(.caption)
                        }
                    }
                    .foregroundStyle(.secondary)
                }
            }
            .padding()
            .background(Color.red.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: - Allergen-Aggregation aus gepinnten Produkten (Kernel-native)

    private func recalcAllergens() {
        let productMap = KernelProduct.loadByIDs(extras.pinnedProductIDs)

        var allCodes = Set<String>()
        for (_, p) in productMap {
            if !p.allergene.isEmpty {
                p.allergene.split(separator: ",").forEach {
                    allCodes.insert(String($0).trimmingCharacters(in: .whitespaces))
                }
            }
        }
        extras.allergenSummary = Array(allCodes).sorted()
        saveExtras(extras)

        // Kernel-PINS synchronisieren
        KernelAuftrag.syncChefIQPins(
            id: jobID,
            allergens: extras.allergenSummary,
            nutrition: extras.nutritionSnapshot
        )
    }

    // MARK: - Data: load/save extras

    private func loadExtras() -> AuftragExtrasPayload {
        guard let s = job?.extras, let data = s.data(using: .utf8) else { return AuftragExtrasPayload() }
        return (try? JSONDecoder().decode(AuftragExtrasPayload.self, from: data)) ?? AuftragExtrasPayload()
    }

    private func saveExtras(_ payload: AuftragExtrasPayload) {
        KernelAuftrag.saveExtras(id: jobID, payload)
    }

    private func updateIsCompleted(_ value: Bool) {
        isCompleted = value
        TheBrain.shared.set("^TASK.\(jobID).IS_COMPLETED", value ? "true" : "false")
    }

    // MARK: - Checklist actions

    private func addStep(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        extras.checklist.append(AuftragChecklistItem(title: t))
        newStepText = ""
        updateIsCompleted(false)
        saveExtras(extras)
    }

    private func toggleStep(_ id: String) {
        guard let idx = extras.checklist.firstIndex(where: { $0.id == id }) else { return }
        extras.checklist[idx].isDone.toggle()

        let allDone = !extras.checklist.isEmpty && extras.checklist.allSatisfy { $0.isDone }
        updateIsCompleted(allDone)

        saveExtras(extras)
    }

    private func deleteStep(_ id: String) {
        extras.checklist.removeAll { $0.id == id }

        let allDone = !extras.checklist.isEmpty && extras.checklist.allSatisfy { $0.isDone }
        updateIsCompleted(allDone)

        saveExtras(extras)
    }

    private func markJobCompleted() {
        KernelAuftrag.setStatus(id: jobID, .completed)
        updateIsCompleted(true)
        for i in extras.checklist.indices {
            extras.checklist[i].isDone = true
        }
        saveExtras(extras)
    }

    private func resetCompletion() {
        updateIsCompleted(false)
        for i in extras.checklist.indices {
            extras.checklist[i].isDone = false
        }
        saveExtras(extras)
    }

    // MARK: - Templates

    private enum TemplateInsertMode { case replace, append }

    /// Dynamische Vorlage: Liest die konfigurierten Betriebsbereiche aus TheBrain
    /// und erstellt fuer jeden Bereich einen "Posten besetzt?"-Checklist-Eintrag.
    private func applyPostenBesetzenTemplate() {
        let brain = TheBrain.shared
        let bereichKeys = brain.keys(prefix: "^BETRIEB.BEREICH.")

        let steps: [String] = bereichKeys.compactMap { key in
            guard let name: String = brain.get(key) else { return nil }
            return "Posten: \(name) besetzt?"
        }

        guard !steps.isEmpty else { return }

        let newItems = steps.map { AuftragChecklistItem(title: $0) }
        extras.checklist.append(contentsOf: newItems)
        updateIsCompleted(false)
        saveExtras(extras)
    }

    private func applyTemplate(_ template: AuftragTemplate, mode: TemplateInsertMode) {
        let newItems = template.steps.map { AuftragChecklistItem(title: $0) }

        if mode == .replace {
            extras.checklist = newItems
        } else {
            extras.checklist.append(contentsOf: newItems)
        }

        updateIsCompleted(false)
        saveExtras(extras)
    }
}
