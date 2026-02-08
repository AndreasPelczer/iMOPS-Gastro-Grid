//
//  SupplierListView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4: Lieferantenbewertung (A.3) — Views
//

import SwiftUI

// MARK: - Supplier List

@available(iOS 17.0, *)
struct SupplierListView: View {
    @State private var store = SupplierStore()
    @State private var showAddSheet = false

    var body: some View {
        List {
            if store.suppliers.isEmpty {
                Text("Noch keine Lieferanten angelegt")
                    .foregroundColor(.secondary)
            }

            ForEach(store.suppliers.filter { $0.aktiv }) { supplier in
                NavigationLink(destination: SupplierDetailView(store: store, supplierId: supplier.id)) {
                    SupplierRow(supplier: supplier)
                }
            }

            let inactive = store.suppliers.filter { !$0.aktiv }
            if !inactive.isEmpty {
                Section("Inaktiv") {
                    ForEach(inactive) { supplier in
                        NavigationLink(destination: SupplierDetailView(store: store, supplierId: supplier.id)) {
                            SupplierRow(supplier: supplier)
                                .opacity(0.5)
                        }
                    }
                }
            }
        }
        .navigationTitle("Lieferanten")
        .toolbar {
            Button("+ Lieferant") { showAddSheet = true }
        }
        .sheet(isPresented: $showAddSheet) {
            AddSupplierSheet(store: store, isPresented: $showAddSheet)
        }
        .onAppear { store.refresh() }
    }
}

// MARK: - Supplier Row

@available(iOS 17.0, *)
struct SupplierRow: View {
    let supplier: SupplierData

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(supplier.name)
                    .font(.headline)
                Text(supplier.kategorie)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if let rating = supplier.letztesRating {
                RatingBadge(rating: rating)
            }

            if supplier.zertifikatAbgelaufen {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.orange)
            }
        }
    }
}

// MARK: - Rating Badge

struct RatingBadge: View {
    let rating: String

    var body: some View {
        Text(rating)
            .font(.caption.bold())
            .padding(6)
            .background(backgroundColor)
            .foregroundColor(.white)
            .cornerRadius(4)
    }

    var backgroundColor: Color {
        switch rating {
        case "A": return .green
        case "B": return .blue
        case "C": return .orange
        default: return .red
        }
    }
}

// MARK: - Supplier Detail

@available(iOS 17.0, *)
struct SupplierDetailView: View {
    let store: SupplierStore
    let supplierId: String
    @State private var evaluations: [EvaluationData] = []
    @State private var showEvalSheet = false

    private var supplier: SupplierData? {
        store.loadSupplier(id: supplierId)
    }

    var body: some View {
        List {
            if let s = supplier {
                Section("Stammdaten") {
                    LabeledContent("Kategorie", value: s.kategorie)
                    if !s.kontakt.isEmpty { LabeledContent("Kontakt", value: s.kontakt) }
                    if !s.telefon.isEmpty { LabeledContent("Telefon", value: s.telefon) }
                    if !s.email.isEmpty { LabeledContent("E-Mail", value: s.email) }
                    if !s.adresse.isEmpty { LabeledContent("Adresse", value: s.adresse) }
                }

                if !s.zertifikatTyp.isEmpty {
                    Section("Zertifikat") {
                        LabeledContent("Typ", value: s.zertifikatTyp)
                        LabeledContent("Gültig bis", value: s.zertifikatBis)
                        if s.zertifikatAbgelaufen {
                            HStack {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundColor(.orange)
                                Text("Zertifikat abgelaufen!")
                                    .foregroundColor(.orange)
                            }
                        }
                    }
                }

                Section("Bewertungen") {
                    Button("+ Neue Bewertung") { showEvalSheet = true }

                    ForEach(evaluations) { eval in
                        HStack {
                            Text(eval.datum)
                                .font(.caption.monospaced())
                            Spacer()
                            Text(String(format: "%.0f%%", eval.gesamt))
                                .font(.caption)
                            RatingBadge(rating: eval.rating)
                        }
                    }
                }

                if !s.notizen.isEmpty {
                    Section("Notizen") {
                        Text(s.notizen)
                    }
                }

                if s.aktiv {
                    Section {
                        Button("Lieferant deaktivieren", role: .destructive) {
                            store.deactivateSupplier(id: supplierId)
                        }
                    }
                }
            }
        }
        .navigationTitle(supplier?.name ?? "Lieferant")
        .sheet(isPresented: $showEvalSheet) {
            AddEvaluationSheet(store: store, supplierId: supplierId, isPresented: $showEvalSheet) {
                evaluations = store.loadEvaluations(supplierId: supplierId)
            }
        }
        .onAppear {
            evaluations = store.loadEvaluations(supplierId: supplierId)
        }
    }
}

// MARK: - Add Supplier Sheet

@available(iOS 17.0, *)
struct AddSupplierSheet: View {
    let store: SupplierStore
    @Binding var isPresented: Bool

    @State private var name = ""
    @State private var kategorie = ""
    @State private var kontakt = ""
    @State private var telefon = ""
    @State private var email = ""
    @State private var zertifikatTyp = ""
    @State private var zertifikatBis = Date()
    @State private var notizen = ""

    private let kategorien = ["Fleisch", "Fisch", "Gemüse", "Obst", "Molkerei", "Getränke", "Trockenwaren", "Gewürze", "Sonstiges"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Pflichtfelder") {
                    TextField("Name", text: $name)
                    Picker("Kategorie", selection: $kategorie) {
                        Text("Auswählen…").tag("")
                        ForEach(kategorien, id: \.self) { k in
                            Text(k).tag(k)
                        }
                    }
                }

                Section("Kontakt") {
                    TextField("Ansprechpartner", text: $kontakt)
                    TextField("Telefon", text: $telefon)
                        .keyboardType(.phonePad)
                    TextField("E-Mail", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                }

                Section("Zertifizierung") {
                    Picker("Zertifikat", selection: $zertifikatTyp) {
                        Text("Keines").tag("")
                        Text("Bio").tag("Bio")
                        Text("IFS Food").tag("IFS")
                        Text("FSSC 22000").tag("FSSC")
                        Text("ISO 22000").tag("ISO22000")
                    }
                    if !zertifikatTyp.isEmpty {
                        DatePicker("Gültig bis", selection: $zertifikatBis, displayedComponents: .date)
                    }
                }

                Section("Notizen") {
                    TextField("Notizen", text: $notizen, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle("Neuer Lieferant")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        let df = ISO8601DateFormatter()
                        df.formatOptions = [.withFullDate]
                        store.addSupplier(
                            name: name,
                            kategorie: kategorie,
                            kontakt: kontakt,
                            telefon: telefon,
                            email: email,
                            zertifikatTyp: zertifikatTyp,
                            zertifikatBis: zertifikatTyp.isEmpty ? "" : df.string(from: zertifikatBis),
                            notizen: notizen
                        )
                        isPresented = false
                    }
                    .disabled(name.isEmpty || kategorie.isEmpty)
                }
            }
        }
    }
}

// MARK: - Add Evaluation Sheet

@available(iOS 17.0, *)
struct AddEvaluationSheet: View {
    let store: SupplierStore
    let supplierId: String
    @Binding var isPresented: Bool
    var onDone: () -> Void

    @State private var qualitaet: Double = 80
    @State private var liefertreue: Double = 80
    @State private var dokumentation: Double = 80
    @State private var compliance: Double = 80

    private var gesamt: Double {
        (qualitaet + liefertreue + dokumentation + compliance) / 4.0
    }

    private var rating: String {
        switch gesamt {
        case 90...100: return "A"
        case 75..<90: return "B"
        case 60..<75: return "C"
        default: return "D"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Bewertungskriterien (0–100)") {
                    VStack(alignment: .leading) {
                        Text("Produktqualität: \(Int(qualitaet))")
                        Slider(value: $qualitaet, in: 0...100, step: 5)
                    }
                    VStack(alignment: .leading) {
                        Text("Liefertreue: \(Int(liefertreue))")
                        Slider(value: $liefertreue, in: 0...100, step: 5)
                    }
                    VStack(alignment: .leading) {
                        Text("Dokumentation: \(Int(dokumentation))")
                        Slider(value: $dokumentation, in: 0...100, step: 5)
                    }
                    VStack(alignment: .leading) {
                        Text("Compliance: \(Int(compliance))")
                        Slider(value: $compliance, in: 0...100, step: 5)
                    }
                }

                Section("Ergebnis") {
                    HStack {
                        Text("Gesamt: \(String(format: "%.0f%%", gesamt))")
                            .font(.headline)
                        Spacer()
                        RatingBadge(rating: rating)
                    }
                }
            }
            .navigationTitle("Bewertung")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { isPresented = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        let userId: String = TheBrain.shared.get("^NAV.ACTIVE_USER") ?? "SYSTEM"
                        store.addEvaluation(
                            supplierId: supplierId,
                            qualitaet: qualitaet,
                            liefertreue: liefertreue,
                            dokumentation: dokumentation,
                            compliance: compliance,
                            bewerter: userId
                        )
                        onDone()
                        isPresented = false
                    }
                }
            }
        }
    }
}
