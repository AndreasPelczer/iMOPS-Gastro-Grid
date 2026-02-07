//
//  SupplierListView.swift
//  iMOPS-Gastro-Grid
//
//  Phase 4 A.3: Lieferanten-Übersicht mit Rating-Badges und Zertifikats-Warnung.
//

import SwiftUI
import SwiftData

@available(iOS 17.0, *)
struct SupplierListView: View {
    @Query(sort: \Supplier.name) var suppliers: [Supplier]
    @Query(sort: \SupplierEvaluation.evaluationDate, order: .reverse) var evaluations: [SupplierEvaluation]
    @Environment(\.modelContext) private var modelContext

    @State private var showAddSupplier = false

    var body: some View {
        List {
            // Warnungen
            let expiredCerts = suppliers.filter { $0.isCertificateExpired }
            let expiringSoon = suppliers.filter { $0.isCertificateExpiringSoon }

            if !expiredCerts.isEmpty || !expiringSoon.isEmpty {
                Section {
                    if !expiredCerts.isEmpty {
                        Label("\(expiredCerts.count) Zertifikat(e) abgelaufen", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                    if !expiringSoon.isEmpty {
                        Label("\(expiringSoon.count) Zertifikat(e) laufen bald ab", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                } header: {
                    Text("Warnungen")
                }
            }

            // Lieferanten
            Section {
                ForEach(suppliers.filter { $0.isActive }) { supplier in
                    NavigationLink {
                        SupplierDetailView(supplier: supplier, evaluations: evaluations.filter { $0.supplierId == supplier.id })
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(supplier.name)
                                    .font(.headline)
                                Text(supplier.category)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            // Letztes Rating
                            if let lastEval = evaluations.first(where: { $0.supplierId == supplier.id }) {
                                RatingBadge(rating: lastEval.rating)
                            }

                            // Zertifikat-Warnung
                            if supplier.isCertificateExpired {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }
            } header: {
                Text("Aktive Lieferanten (\(suppliers.filter { $0.isActive }.count))")
            }
        }
        .navigationTitle("Lieferanten")
        .toolbar {
            Button {
                showAddSupplier = true
            } label: {
                Label("Lieferant", systemImage: "plus")
            }
        }
        .sheet(isPresented: $showAddSupplier) {
            AddSupplierView()
        }
    }
}

// MARK: - Rating Badge

@available(iOS 17.0, *)
struct RatingBadge: View {
    let rating: String

    var body: some View {
        Text(rating)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(backgroundColor)
            .foregroundStyle(.white)
            .cornerRadius(4)
    }

    var backgroundColor: Color {
        switch rating {
        case "A": return .green
        case "B": return .blue
        case "C": return .orange
        default:  return .red
        }
    }
}

// MARK: - Supplier Detail

@available(iOS 17.0, *)
struct SupplierDetailView: View {
    let supplier: Supplier
    let evaluations: [SupplierEvaluation]

    @Environment(\.modelContext) private var modelContext
    @State private var showAddEvaluation = false

    var body: some View {
        List {
            Section {
                LabeledContent("Kategorie", value: supplier.category)
                if let contact = supplier.contactPerson {
                    LabeledContent("Kontakt", value: contact)
                }
                if let phone = supplier.phone {
                    LabeledContent("Telefon", value: phone)
                }
                if let cert = supplier.certificateType {
                    LabeledContent("Zertifikat", value: cert)
                }
                if let validUntil = supplier.certificateValidUntil {
                    LabeledContent("G\u{00FC}ltig bis") {
                        Text(validUntil.formatted(date: .abbreviated, time: .omitted))
                            .foregroundStyle(supplier.isCertificateExpired ? .red : .primary)
                    }
                }
            } header: {
                Text("Stammdaten")
            }

            Section {
                if evaluations.isEmpty {
                    Text("Noch keine Bewertungen")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(evaluations) { eval in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(eval.evaluationDate.formatted(date: .abbreviated, time: .omitted))
                                Spacer()
                                RatingBadge(rating: eval.rating)
                            }
                            HStack(spacing: 12) {
                                ScoreLabel(label: "Q", value: eval.qualityScore)
                                ScoreLabel(label: "L", value: eval.deliveryScore)
                                ScoreLabel(label: "D", value: eval.documentationScore)
                                ScoreLabel(label: "C", value: eval.complianceScore)
                            }
                            .font(.caption)
                        }
                    }
                }
            } header: {
                Text("Bewertungen")
            }
        }
        .navigationTitle(supplier.name)
        .toolbar {
            Button {
                showAddEvaluation = true
            } label: {
                Label("Bewertung", systemImage: "plus")
            }
        }
        .sheet(isPresented: $showAddEvaluation) {
            AddEvaluationView(supplierId: supplier.id)
        }
    }
}

@available(iOS 17.0, *)
struct ScoreLabel: View {
    let label: String
    let value: Double

    var body: some View {
        HStack(spacing: 2) {
            Text(label)
                .foregroundStyle(.secondary)
            Text(String(format: "%.0f", value))
                .bold()
        }
    }
}

// MARK: - Add Supplier

@available(iOS 17.0, *)
struct AddSupplierView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var category = "Fleisch"
    @State private var contactPerson = ""
    @State private var phone = ""
    @State private var certificateType = ""
    @State private var certificateValidUntil = Date()
    @State private var hasCertificate = false

    private let categories = ["Fleisch", "Fisch", "Gem\u{00FC}se", "Obst", "Molkerei", "Trockenwaren", "Getr\u{00E4}nke", "Sonstiges"]

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
                Picker("Kategorie", selection: $category) {
                    ForEach(categories, id: \.self) { c in Text(c).tag(c) }
                }
                TextField("Kontaktperson", text: $contactPerson)
                TextField("Telefon", text: $phone)

                Toggle("Zertifikat vorhanden", isOn: $hasCertificate)
                if hasCertificate {
                    TextField("Zertifikatstyp (Bio, IFS, FSSC)", text: $certificateType)
                    DatePicker("G\u{00FC}ltig bis", selection: $certificateValidUntil, displayedComponents: .date)
                }
            }
            .navigationTitle("Neuer Lieferant")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { save() }
                        .disabled(name.isEmpty)
                }
            }
        }
    }

    private func save() {
        let supplier = Supplier(name: name, category: category)
        supplier.contactPerson = contactPerson.isEmpty ? nil : contactPerson
        supplier.phone = phone.isEmpty ? nil : phone
        if hasCertificate {
            supplier.certificateType = certificateType.isEmpty ? nil : certificateType
            supplier.certificateValidUntil = certificateValidUntil
        }
        modelContext.insert(supplier)
        try? modelContext.save()

        TheBrain.shared.auditTrail?.log(
            action: "SUPPLIER_CREATED",
            userId: "SYSTEM",
            details: "Lieferant: \(name) (\(category))",
            actorType: .system,
            objectType: "Supplier",
            objectId: supplier.id.uuidString,
            result: .ok
        )
        dismiss()
    }
}

// MARK: - Add Evaluation

@available(iOS 17.0, *)
struct AddEvaluationView: View {
    let supplierId: UUID
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var qualityScore: Double = 80
    @State private var deliveryScore: Double = 80
    @State private var documentationScore: Double = 80
    @State private var complianceScore: Double = 80
    @State private var notes = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading) {
                        Text("Produktqualit\u{00E4}t: \(Int(qualityScore))")
                        Slider(value: $qualityScore, in: 0...100, step: 5)
                    }
                    VStack(alignment: .leading) {
                        Text("Liefertreue: \(Int(deliveryScore))")
                        Slider(value: $deliveryScore, in: 0...100, step: 5)
                    }
                    VStack(alignment: .leading) {
                        Text("Dokumentation: \(Int(documentationScore))")
                        Slider(value: $documentationScore, in: 0...100, step: 5)
                    }
                    VStack(alignment: .leading) {
                        Text("Compliance: \(Int(complianceScore))")
                        Slider(value: $complianceScore, in: 0...100, step: 5)
                    }
                } header: {
                    Text("Kriterien (0-100)")
                }

                Section {
                    let avg = (qualityScore + deliveryScore + documentationScore + complianceScore) / 4.0
                    LabeledContent("Durchschnitt", value: String(format: "%.0f", avg))
                    LabeledContent("Rating") {
                        RatingBadge(rating: avg >= 90 ? "A" : avg >= 75 ? "B" : avg >= 60 ? "C" : "D")
                    }
                } header: {
                    Text("Ergebnis")
                }

                TextField("Anmerkungen", text: $notes, axis: .vertical)
                    .lineLimit(3)
            }
            .navigationTitle("Bewertung")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") { save() }
                }
            }
        }
    }

    private func save() {
        let eval = SupplierEvaluation(
            supplierId: supplierId,
            evaluatedBy: "SYSTEM",
            qualityScore: qualityScore,
            deliveryScore: deliveryScore,
            documentationScore: documentationScore,
            complianceScore: complianceScore
        )
        eval.notes = notes.isEmpty ? nil : notes
        modelContext.insert(eval)
        try? modelContext.save()

        TheBrain.shared.auditTrail?.log(
            action: "SUPPLIER_EVALUATED",
            userId: "SYSTEM",
            details: "Rating: \(eval.rating) (Score: \(String(format: "%.0f", eval.overallScore)))",
            actorType: .system,
            objectType: "SupplierEvaluation",
            objectId: eval.id.uuidString,
            result: .ok,
            ruleId: HACCPRule.supplierCheck,
            sopId: "SOP-SUPPLY-01"
        )
        dismiss()
    }
}
