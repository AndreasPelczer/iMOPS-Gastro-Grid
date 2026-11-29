//
//  AllergenMatrixView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Allergen-Matrix (A.4) — Views
//

import SwiftUI

// MARK: - Die Entscheidung, was eine Zelle zeigt (rein, ohne SwiftUI)
//
// Der Riegel vom 29.11.2026: diese Matrix zeigte bis heute NUR die getippte
// Handliste. Wo aus den Zutaten etwas anderes folgt, stand hier ein "-" —
// also ein stilles "nein" ueber einem gerechneten "ja". Das ist der
// gefaehrlichste Zustand, den eine Allergenanzeige haben kann.
//
// Regel wie ueberall im Aufroller: gerechnet schlaegt getippt NICHT still
// tot. Beides wird gezeigt, der Widerspruch wird benannt.

enum MatrixZelle: Equatable {
    /// Getippt und gerechnet sagen dasselbe — oder es wurde (noch) nicht gerechnet.
    case getippt
    /// 🔴 Aus den Zutaten gerechnet, aber in der Handliste NICHT angekreuzt.
    case nurGerechnet
    /// Angekreuzt, aber aus den Zutaten nicht herleitbar. Kein Fehler — aber begruendungspflichtig.
    case nurGetippt
    /// Kreuzkontamination laut Handliste.
    case kreuz
    /// Nichts von beidem.
    case leer
}

enum AllergenMatrixLogik {

    /// `gerechnet == nil` heisst: fuer dieses Gericht liegen keine Zutaten vor,
    /// es wurde nichts gerechnet. Dann gilt die Handliste unwidersprochen —
    /// aber sie gilt nicht als bestaetigt.
    static func zelle(code: String,
                      getippt: [String],
                      kreuz: [String],
                      gerechnet: [String]?) -> MatrixZelle {
        let istGetippt = getippt.contains(code)
        guard let gerechnet else {
            if istGetippt { return .getippt }
            return kreuz.contains(code) ? .kreuz : .leer
        }
        let istGerechnet = gerechnet.contains(code)
        switch (istGetippt, istGerechnet) {
        case (true, true):   return .getippt
        case (false, true):  return .nurGerechnet
        case (true, false):  return .nurGetippt
        case (false, false): return kreuz.contains(code) ? .kreuz : .leer
        }
    }
}

// MARK: - Allergen Matrix View

@available(iOS 17.0, *)
struct AllergenMatrixView: View {
    @State private var store = AllergenStore()
    @State private var rezeptStore = RezeptStore()
    @State private var showAddSheet = false

    /// Gerechnete Ergebnisse, nach normalisiertem Gerichtnamen.
    /// Dieselbe Zuordnung wie im Rezept-Editor — ueber den Namen, weil die
    /// Handliste ihre eigenen IDs fuehrt.
    private var gerechnet: [String: RezeptUebersicht] {
        Dictionary(rezeptStore.rezepte.map { (ZutatName.normalisiert($0.name), $0) },
                   uniquingKeysWith: { a, _ in a })
    }

    var body: some View {
        VStack(spacing: 0) {
            if store.rezepte.isEmpty {
                ContentUnavailableView {
                    Label("Keine Rezepte", systemImage: "fork.knife")
                } description: {
                    Text("Füge Rezepte hinzu um die Allergen-Matrix zu sehen.")
                }
            } else {
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 0) {
                        // Header
                        HStack(spacing: 0) {
                            Text("Gericht")
                                .frame(width: 140, alignment: .leading)
                                .font(.caption.bold())
                                .padding(.leading, 8)

                            ForEach(Allergen.allCases, id: \.self) { allergen in
                                Text(allergen.rawValue)
                                    .frame(width: 28)
                                    .font(.caption2.bold())
                            }
                        }
                        .padding(.vertical, 6)
                        .background(Color(UIColor.secondarySystemBackground))

                        Divider()

                        // Rows
                        ScrollView(.vertical) {
                            VStack(spacing: 0) {
                                ForEach(store.rezepte) { rezept in
                                    let uebersicht = gerechnet[ZutatName.normalisiert(rezept.name)]
                                    let codes = uebersicht?.ergebnis?.allergene
                                    HStack(spacing: 0) {
                                        HStack(spacing: 4) {
                                            Image(systemName: zeichen(uebersicht).name)
                                                .foregroundStyle(zeichen(uebersicht).farbe)
                                                .font(.caption2)
                                            Text(rezept.name)
                                                .lineLimit(1)
                                                .font(.caption)
                                        }
                                        .frame(width: 140, alignment: .leading)
                                        .padding(.leading, 8)

                                        ForEach(Allergen.allCases, id: \.self) { allergen in
                                            zelleAnsicht(AllergenMatrixLogik.zelle(
                                                code: allergen.rawValue,
                                                getippt: rezept.enthaelt,
                                                kreuz: rezept.kreuzkontamination,
                                                gerechnet: codes))
                                        }
                                    }
                                    .padding(.vertical, 4)
                                    Divider()
                                }
                            }
                        }
                    }
                    .padding(.trailing, 8)
                }
            }

            // Legende
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 14) {
                    legendeStueck("checkmark.circle.fill", .red, "Enthält")
                    legendeStueck("exclamationmark.triangle.fill", .red, "gerechnet, nicht getippt")
                    legendeStueck("questionmark.circle", .orange, "getippt, nicht gerechnet")
                    legendeStueck("exclamationmark.triangle", .orange, "Kreuzkontamination")
                }
                Text("Diese Matrix zeigt die getippte Handliste. Wo Zutaten hinterlegt sind, "
                     + "rechnet der Mops gegen — ein rotes Dreieck ist ein Widerspruch, "
                     + "kein Schönheitsfehler. Gerechnet wird im Rezept-Editor.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(UIColor.secondarySystemBackground))
        }
        .navigationTitle("Allergen-Matrix")
        .toolbar {
            Button("+ Rezept") { showAddSheet = true }
        }
        .sheet(isPresented: $showAddSheet) {
            AddRecipeAllergenSheet(store: store, isPresented: $showAddSheet)
        }
        .onAppear {
            store.refresh()
            rezeptStore.nurMitZutaten = true
            rezeptStore.refresh()
        }
    }

    // MARK: Darstellung

    @ViewBuilder
    private func zelleAnsicht(_ zustand: MatrixZelle) -> some View {
        switch zustand {
        case .getippt:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color.red).frame(width: 28).font(.caption2)
        case .nurGerechnet:
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.red).frame(width: 28).font(.caption2)
        case .nurGetippt:
            Image(systemName: "questionmark.circle")
                .foregroundStyle(Color.orange).frame(width: 28).font(.caption2)
        case .kreuz:
            Image(systemName: "exclamationmark.triangle")
                .foregroundStyle(Color.orange).frame(width: 28).font(.caption2)
        case .leer:
            Text("-")
                .foregroundStyle(Color(UIColor.tertiaryLabel)).frame(width: 28).font(.caption2)
        }
    }

    private func zeichen(_ u: RezeptUebersicht?) -> (name: String, farbe: Color) {
        guard let u, u.ergebnis != nil else { return ("circle.dashed", .secondary) }
        if let ab = u.abgleich, !ab.stimmig { return ("exclamationmark.triangle.fill", .red) }
        return u.istVollstaendig ? ("checkmark.seal.fill", .green)
                                 : ("exclamationmark.circle.fill", .orange)
    }

    private func legendeStueck(_ bild: String, _ farbe: Color, _ text: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: bild).foregroundStyle(farbe).font(.caption2)
            Text(text).font(.caption2)
        }
    }
}

// MARK: - Add Recipe Allergen Sheet

@available(iOS 17.0, *)
struct AddRecipeAllergenSheet: View {
    let store: AllergenStore
    @Binding var isPresented: Bool

    @State private var name = ""
    @State private var enthaelt: Set<String> = []
    @State private var kreuz: Set<String> = []

    var body: some View {
        NavigationStack {
            Form {
                Section("Rezept") {
                    TextField("Rezeptname", text: $name)
                }

                Section("Enthält Allergen") {
                    ForEach(Allergen.allCases, id: \.self) { allergen in
                        Toggle(isOn: Binding(
                            get: { enthaelt.contains(allergen.rawValue) },
                            set: { on in
                                if on { enthaelt.insert(allergen.rawValue) }
                                else { enthaelt.remove(allergen.rawValue) }
                            }
                        )) {
                            HStack {
                                Text(allergen.rawValue)
                                    .font(.caption.bold().monospaced())
                                    .frame(width: 20)
                                Text(allergen.name)
                            }
                        }
                        .tint(.red)
                    }
                }

                Section("Kreuzkontamination möglich") {
                    ForEach(Allergen.allCases, id: \.self) { allergen in
                        if !enthaelt.contains(allergen.rawValue) {
                            Toggle(isOn: Binding(
                                get: { kreuz.contains(allergen.rawValue) },
                                set: { on in
                                    if on { kreuz.insert(allergen.rawValue) }
                                    else { kreuz.remove(allergen.rawValue) }
                                }
                            )) {
                                HStack {
                                    Text(allergen.rawValue)
                                        .font(.caption.bold().monospaced())
                                        .frame(width: 20)
                                    Text(allergen.name)
                                }
                            }
                            .tint(.orange)
                        }
                    }
                }
            }
            .navigationTitle("Rezept-Allergene")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        store.addRezept(
                            name: name,
                            enthaelt: Array(enthaelt).sorted(),
                            kreuzkontamination: Array(kreuz).sorted()
                        )
                        isPresented = false
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}
