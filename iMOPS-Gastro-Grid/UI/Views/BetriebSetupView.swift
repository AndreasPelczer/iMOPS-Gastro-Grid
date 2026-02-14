//
//  BetriebSetupView.swift
//  iMOPS-Gastro-Grid
//
//  5-Schritt Setup-Wizard (branchenunabhängig):
//
//  Schritt 1: Betriebsname
//  Schritt 2: Branche wählen (NEU – dynamisch)
//  Schritt 3: Produktgruppen (passt sich an Branche an)
//  Schritt 4: Bereiche (passt sich an Branche an)
//  Schritt 5: Startmodus (Leer / Mit Beispielen)
//

import SwiftUI
import os

// MARK: - Modelle

struct Produktgruppe: Identifiable, Hashable {
    let id: String
    let name: String
    let icon: String
}

struct Betriebsbereich: Identifiable, Hashable {
    let id: String
    let name: String
    let icon: String
}

// MARK: - Setup View

@available(iOS 17.0, *)
struct BetriebSetupView: View {
    @Environment(\.dismiss) private var dismiss
    private let brain = TheBrain.shared

    @State private var step = 0
    @State private var betriebsname = ""
    @State private var selectedBranche: Branche?
    @State private var selectedGruppen: Set<String> = []
    @State private var selectedBereiche: Set<String> = []
    @State private var startMitBeispielen = true

    private let totalSteps = 5

    /// Produktgruppen/Bereiche der gewählten Branche
    private var produktgruppen: [Produktgruppe] {
        selectedBranche?.produktgruppen ?? []
    }
    private var bereiche: [Betriebsbereich] {
        selectedBranche?.bereiche ?? []
    }

    private var canAdvance: Bool {
        switch step {
        case 0: return !betriebsname.trimmingCharacters(in: .whitespaces).isEmpty
        case 1: return selectedBranche != nil
        case 2: return !selectedGruppen.isEmpty
        case 3: return !selectedBereiche.isEmpty
        default: return true
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                stepIndicator

                TabView(selection: $step) {
                    step1BetriebsName.tag(0)
                    step2Branche.tag(1)
                    step3Produktgruppen.tag(2)
                    step4Bereiche.tag(3)
                    step5Startmodus.tag(4)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: step)

                bottomButtons
            }
            .navigationTitle("Betrieb einrichten")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Step Indicator

    private var stepIndicator: some View {
        HStack(spacing: 6) {
            ForEach(0..<totalSteps, id: \.self) { i in
                Capsule()
                    .fill(i <= step
                        ? Color(red: 0.30, green: 0.69, blue: 0.31)
                        : Color.gray.opacity(0.3))
                    .frame(height: 4)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

    // MARK: - Step 1: Betriebsname

    private var step1BetriebsName: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "building.2.fill")
                .font(.system(size: 60))
                .foregroundStyle(Color(red: 0.91, green: 0.35, blue: 0.24))

            Text("Wie heißt dein Betrieb?")
                .font(.title2.bold())

            TextField("z.B. Gasthaus Pelczer", text: $betriebsname)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 40)

            Text("Du kannst den Namen später in den Einstellungen ändern.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }

    // MARK: - Step 2: Branche (NEU)

    private var step2Branche: some View {
        VStack(spacing: 16) {
            Text("In welcher Branche bist du tätig?")
                .font(.title2.bold())
                .padding(.top, 24)

            Text("Produktgruppen und Bereiche passen sich an deine Auswahl an.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(BranchenKatalog.alle) { branche in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if selectedBranche?.id != branche.id {
                                selectedGruppen.removeAll()
                                selectedBereiche.removeAll()
                            }
                            selectedBranche = branche
                        }
                    } label: {
                        let isSelected = selectedBranche?.id == branche.id
                        VStack(spacing: 10) {
                            Image(systemName: branche.icon)
                                .font(.title)
                            Text(branche.name)
                                .font(.subheadline.weight(.medium))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(isSelected
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31).opacity(0.15)
                                    : Color.gray.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isSelected
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : Color.clear, lineWidth: 2)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)

            Spacer()
        }
    }

    // MARK: - Step 3: Produktgruppen (dynamisch)

    private var step3Produktgruppen: some View {
        VStack(spacing: 16) {
            Text("Was produziert ihr?")
                .font(.title2.bold())
                .padding(.top, 24)

            if let branche = selectedBranche {
                Text("Typisch für \(branche.name) – wähle alle zutreffenden.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(produktgruppen) { gruppe in
                    let isSelected = selectedGruppen.contains(gruppe.id)
                    Button {
                        if isSelected {
                            selectedGruppen.remove(gruppe.id)
                        } else {
                            selectedGruppen.insert(gruppe.id)
                        }
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: gruppe.icon)
                                .font(.title2)
                            Text(gruppe.name)
                                .font(.subheadline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(isSelected
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31).opacity(0.15)
                                    : Color.gray.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(isSelected
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : Color.clear, lineWidth: 2)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)

            Spacer()
        }
    }

    // MARK: - Step 4: Bereiche (dynamisch)

    private var step4Bereiche: some View {
        VStack(spacing: 16) {
            Text("Welche Bereiche hat euer Betrieb?")
                .font(.title2.bold())
                .padding(.top, 24)

            Text("iMOPS erstellt Reinigungs- und Kontrollpläne für jeden Bereich.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            List {
                ForEach(bereiche) { bereich in
                    let isSelected = selectedBereiche.contains(bereich.id)
                    Button {
                        if isSelected {
                            selectedBereiche.remove(bereich.id)
                        } else {
                            selectedBereiche.insert(bereich.id)
                        }
                    } label: {
                        HStack {
                            Image(systemName: bereich.icon)
                                .frame(width: 28)
                                .foregroundStyle(isSelected
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : .secondary)
                            Text(bereich.name)
                            Spacer()
                            Image(systemName: isSelected
                                ? "checkmark.circle.fill"
                                : "circle")
                                .foregroundStyle(isSelected
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : .secondary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .listStyle(.insetGrouped)
        }
    }

    // MARK: - Step 5: Startmodus

    private var step5Startmodus: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "wand.and.stars")
                .font(.system(size: 60))
                .foregroundStyle(Color(red: 1.0, green: 0.65, blue: 0.15))

            Text("Wie möchtest du starten?")
                .font(.title2.bold())

            VStack(spacing: 12) {
                startModusButton(
                    title: "Mit Beispielen",
                    subtitle: "Kontrollpläne werden für deine Bereiche angelegt.",
                    icon: "sparkles",
                    selected: startMitBeispielen
                ) {
                    startMitBeispielen = true
                }

                startModusButton(
                    title: "Leer starten",
                    subtitle: "Du legst alles selbst an. Für erfahrene Nutzer.",
                    icon: "doc",
                    selected: !startMitBeispielen
                ) {
                    startMitBeispielen = false
                }
            }
            .padding(.horizontal)

            Spacer()
        }
    }

    private func startModusButton(title: String, subtitle: String, icon: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color(red: 0.30, green: 0.69, blue: 0.31))
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selected
                        ? Color(red: 0.30, green: 0.69, blue: 0.31).opacity(0.1)
                        : Color.gray.opacity(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selected
                        ? Color(red: 0.30, green: 0.69, blue: 0.31)
                        : .clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom Buttons

    private var bottomButtons: some View {
        HStack {
            if step > 0 {
                Button("Zurück") {
                    withAnimation { step -= 1 }
                }
                .foregroundStyle(.secondary)
            }

            Spacer()

            if step < totalSteps - 1 {
                Button("Weiter") {
                    withAnimation { step += 1 }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.30, green: 0.69, blue: 0.31))
                .disabled(!canAdvance)
            } else {
                Button("Fertig") {
                    saveAndDismiss()
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.30, green: 0.69, blue: 0.31))
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }

    // MARK: - Save

    private func saveAndDismiss() {
        let name = betriebsname.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty {
            brain.set("^BETRIEB.NAME", name)
        }

        // Branche
        if let branche = selectedBranche {
            brain.set("^BETRIEB.BRANCHE", branche.id)
            brain.set("^BETRIEB.BRANCHE.NAME", branche.name)
        }

        // Produktgruppen
        for gruppeId in selectedGruppen {
            brain.set("^BETRIEB.PRODUKTGRUPPE.\(gruppeId)", "true")
        }

        // Bereiche
        let gewaehlte = bereiche.filter { selectedBereiche.contains($0.id) }
        for bereich in gewaehlte {
            brain.set("^BETRIEB.BEREICH.\(bereich.id)", bereich.name)
        }

        // Startmodus
        brain.set("^BETRIEB.STARTMODUS", startMitBeispielen ? "beispiele" : "leer")

        if startMitBeispielen {
            seedDefaults(bereiche: gewaehlte)
        }

        brain.set("^BETRIEB.SETUP.COMPLETE", "true")
        Logger(subsystem: "com.deadrabbit.imops", category: "Setup").info("Betrieb '\(name)' eingerichtet. Branche: \(selectedBranche?.name ?? "-"), \(selectedGruppen.count) Gruppen, \(gewaehlte.count) Bereiche, Beispiele: \(startMitBeispielen)")
        dismiss()
    }

    // MARK: - Default Seed

    private func seedDefaults(bereiche: [Betriebsbereich]) {
        let cleanStore = CleaningStore()
        let pestStore = PestControlStore()

        for bereich in bereiche {
            let frequenz: String
            switch bereich.id {
            case "KUECHE", "SPUELKUECHE": frequenz = "daily"
            case "KUEHLRAUM", "LAGER": frequenz = "weekly"
            default: frequenz = "daily"
            }
            cleanStore.addSchedule(bereich: bereich.id, frequenz: frequenz)

            if ["KUECHE", "LAGER", "KUEHLRAUM", "LIEFERZONE"].contains(bereich.id) {
                pestStore.addStation(nr: "K-\(bereich.id.prefix(3))", ort: bereich.name, typ: "Köderbox")
            }
        }

        cleanStore.refresh()
        pestStore.refresh()
    }
}
