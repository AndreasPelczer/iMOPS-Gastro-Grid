//
//  BetriebSetupView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 6.5.0: Betrieb-Setup Wizard (4 Schritte)
//  Wird beim ersten App-Start als fullScreenCover angezeigt.
//
//  Schritt 1: Betriebsname
//  Schritt 2: Produktgruppen (Checkboxen)
//  Schritt 3: Bereiche (Multi-Select)
//  Schritt 4: Startmodus (Leer / Mit Beispielen)
//

import SwiftUI

// MARK: - Produktgruppen & Bereiche

struct Produktgruppe: Identifiable {
    let id: String
    let name: String
    let icon: String
    var selected: Bool = false
}

struct Betriebsbereich: Identifiable {
    let id: String
    let name: String
    let icon: String
    var selected: Bool = false
}

// MARK: - Setup View

@available(iOS 17.0, *)
struct BetriebSetupView: View {
    @Environment(\.dismiss) private var dismiss
    private let brain = TheBrain.shared

    @State private var step = 0
    @State private var betriebsname = ""

    @State private var produktgruppen: [Produktgruppe] = [
        Produktgruppe(id: "kueche", name: "Küche", icon: "frying.pan"),
        Produktgruppe(id: "baeckerei", name: "Bäckerei", icon: "birthday.cake"),
        Produktgruppe(id: "konditorei", name: "Konditorei", icon: "cup.and.saucer"),
        Produktgruppe(id: "fleischerei", name: "Fleischerei", icon: "fork.knife"),
        Produktgruppe(id: "fischhandel", name: "Fischhandel", icon: "fish"),
        Produktgruppe(id: "catering", name: "Catering", icon: "takeoutbag.and.cup.and.straw"),
    ]

    @State private var bereiche: [Betriebsbereich] = [
        Betriebsbereich(id: "KUECHE", name: "Küche", icon: "flame"),
        Betriebsbereich(id: "LAGER", name: "Lager", icon: "archivebox"),
        Betriebsbereich(id: "KUEHLRAUM", name: "Kühlraum", icon: "thermometer.snowflake"),
        Betriebsbereich(id: "SPUELKUECHE", name: "Spülküche", icon: "drop.triangle"),
        Betriebsbereich(id: "GASTRAUM", name: "Gastraum", icon: "person.2"),
        Betriebsbereich(id: "EMPFANG", name: "Empfang", icon: "door.left.hand.open"),
        Betriebsbereich(id: "LIEFERZONE", name: "Lieferzone", icon: "truck.box"),
    ]

    @State private var startMitBeispielen = true

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Progress Indicator
                stepIndicator

                // Content
                TabView(selection: $step) {
                    step1BetriebsName.tag(0)
                    step2Produktgruppen.tag(1)
                    step3Bereiche.tag(2)
                    step4Startmodus.tag(3)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut, value: step)

                // Navigation Buttons
                bottomButtons
            }
            .navigationTitle("Betrieb einrichten")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Step Indicator

    private var stepIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<4, id: \.self) { i in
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

    // MARK: - Step 2: Produktgruppen

    private var step2Produktgruppen: some View {
        VStack(spacing: 16) {
            Text("Was produziert ihr?")
                .font(.title2.bold())
                .padding(.top, 24)

            Text("Wähle alle zutreffenden Bereiche.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach($produktgruppen) { $gruppe in
                    Button {
                        gruppe.selected.toggle()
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
                                .fill(gruppe.selected
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31).opacity(0.15)
                                    : Color.gray.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(gruppe.selected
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

    // MARK: - Step 3: Bereiche

    private var step3Bereiche: some View {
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
                ForEach($bereiche) { $bereich in
                    Button {
                        bereich.selected.toggle()
                    } label: {
                        HStack {
                            Image(systemName: bereich.icon)
                                .frame(width: 28)
                                .foregroundStyle(bereich.selected
                                    ? Color(red: 0.30, green: 0.69, blue: 0.31)
                                    : .secondary)
                            Text(bereich.name)
                            Spacer()
                            if bereich.selected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color(red: 0.30, green: 0.69, blue: 0.31))
                            } else {
                                Image(systemName: "circle")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .listStyle(.insetGrouped)
        }
    }

    // MARK: - Step 4: Startmodus

    private var step4Startmodus: some View {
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
                    subtitle: "Reinigungspläne und Kontrollstationen werden für deine Bereiche angelegt.",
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

            if step < 3 {
                Button("Weiter") {
                    withAnimation { step += 1 }
                }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.30, green: 0.69, blue: 0.31))
                .disabled(step == 0 && betriebsname.trimmingCharacters(in: .whitespaces).isEmpty)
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

        for gruppe in produktgruppen where gruppe.selected {
            brain.set("^BETRIEB.PRODUKTGRUPPE.\(gruppe.id)", "true")
        }

        let selectedBereiche = bereiche.filter { $0.selected }
        for bereich in selectedBereiche {
            brain.set("^BETRIEB.BEREICH.\(bereich.id)", bereich.name)
        }

        if startMitBeispielen {
            seedDefaults(bereiche: selectedBereiche)
        }

        brain.set("^BETRIEB.SETUP.COMPLETE", "true")
        print("iMOPS-SETUP: Betrieb '\(name)' eingerichtet. \(selectedBereiche.count) Bereiche, Beispiele: \(startMitBeispielen)")
        dismiss()
    }

    // MARK: - Default Seed

    private func seedDefaults(bereiche: [Betriebsbereich]) {
        let cleanStore = CleaningStore()
        let pestStore = PestControlStore()

        for bereich in bereiche {
            // Reinigungsplan für jeden Bereich
            let frequenz: String
            switch bereich.id {
            case "KUECHE", "SPUELKUECHE": frequenz = "daily"
            case "KUEHLRAUM", "LAGER": frequenz = "weekly"
            default: frequenz = "daily"
            }
            cleanStore.addSchedule(bereich: bereich.id, frequenz: frequenz)

            // Schädlingskontrolle für relevante Bereiche
            if ["KUECHE", "LAGER", "KUEHLRAUM", "LIEFERZONE"].contains(bereich.id) {
                pestStore.addStation(nr: "K-\(bereich.id.prefix(3))", ort: bereich.name, typ: "Köderbox")
            }
        }

        cleanStore.refresh()
        pestStore.refresh()
    }
}
