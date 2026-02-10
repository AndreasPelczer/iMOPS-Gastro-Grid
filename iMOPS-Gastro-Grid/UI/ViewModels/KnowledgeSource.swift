// Paket 1 Phase A: CoreData-frei (Kernel statt CDProduct/CDLexikonEntry).
//
//  KnowledgeSource.swift
//  iMOPS-Gastro-Grid
//

import SwiftUI

enum KnowledgeSource: String, CaseIterable, Identifiable {
    case alle = "Alle"
    case natur = "Natur"
    case hering = "Hering"
    case lieferant = "Lieferant"
    var id: String { rawValue }
}

enum KnowledgeItem: Identifiable, Hashable {
    case product(String)   // product ID
    case lexikon(String)   // lexikon entry ID

    var id: String {
        switch self {
        case .product(let pid): return "product-\(pid)"
        case .lexikon(let lid): return "lexikon-\(lid)"
        }
    }
}

struct KnowledgeHubView: View {
    @State private var source: KnowledgeSource = .alle
    @State private var searchText: String = ""
    @State private var selectedCategory: String = "Alle"

    @State private var categories: [String] = []
    @State private var results: [KnowledgeItem] = []

    var body: some View {
        List {
            Section {
                Picker("Quelle", selection: $source) {
                    ForEach(KnowledgeSource.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                TextField("Suchen… (Name/Beschreibung/Code)", text: $searchText)
                    .textInputAutocapitalization(.never)
            }

            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        chip("Alle")
                        ForEach(categories, id: \.self) { chip($0) }
                    }
                    .padding(.vertical, 6)
                }
                .listRowInsets(EdgeInsets())
            }

            Section("Ergebnisse") {
                if results.isEmpty {
                    ContentUnavailableView("Keine Treffer", systemImage: "magnifyingglass")
                } else {
                    ForEach(results, id: \.self) { item in
                        NavigationLink {
                            KnowledgeDetailRouter(item: item)
                        } label: {
                            KnowledgeRow(item: item)
                        }
                    }
                }
            }
        }
        .navigationTitle("Knowledge")
        .onAppear {
            rebuildCategories()
            refreshResults()
        }
        .onChange(of: source) { refreshResults() }
        .onChange(of: searchText) { refreshResults() }
        .onChange(of: selectedCategory) { refreshResults() }
    }

    private func chip(_ title: String) -> some View {
        Button {
            selectedCategory = title
        } label: {
            Text(title)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(selectedCategory == title ? Color.blue : Color.gray.opacity(0.2))
                .foregroundColor(selectedCategory == title ? .white : .primary)
                .cornerRadius(20)
        }
        .buttonStyle(.plain)
    }

    private func rebuildCategories() {
        let productCats = KernelProduct.categories()
        let lexCats = KernelLexikonEntry.categories()
        categories = Array(Set(productCats + lexCats)).sorted()
    }

    private func refreshResults() {
        let term = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let cat = selectedCategory

        let productItems = fetchProductItems(term: term, category: cat, source: source)
        let lexItems = fetchLexikonItems(term: term, category: cat, source: source)

        results = productItems + lexItems
    }

    private func fetchProductItems(term: String, category: String, source: KnowledgeSource) -> [KnowledgeItem] {
        var products = KernelProduct.loadAll()

        if source != .alle {
            products = products.filter { $0.dataSource == source.rawValue }
        }
        if category != "Alle" {
            products = products.filter { $0.kategorie == category }
        }
        if !term.isEmpty {
            let q = term.lowercased()
            products = products.filter {
                $0.name.lowercased().contains(q) ||
                $0.beschreibung.lowercased().contains(q)
            }
        }

        return Array(products.prefix(200)).map { .product($0.id) }
    }

    private func fetchLexikonItems(term: String, category: String, source: KnowledgeSource) -> [KnowledgeItem] {
        if source == .natur || source == .lieferant { return [] }

        var entries = KernelLexikonEntry.loadAll()

        if category != "Alle" {
            entries = entries.filter { $0.kategorie == category }
        }
        if !term.isEmpty {
            let q = term.lowercased()
            entries = entries.filter {
                $0.name.lowercased().contains(q) ||
                $0.code.lowercased().contains(q) ||
                $0.beschreibung.lowercased().contains(q)
            }
        }

        return Array(entries.prefix(200)).map { .lexikon($0.id) }
    }
}
