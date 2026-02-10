// Paket 1 Phase A: CoreData-frei (Kernel statt CDProduct/CDLexikonEntry).
//
//  KnowledgeHomeView.swift
//  iMOPS-Gastro-Grid
//

import SwiftUI

/// Modernes Knowledge-Home: Produkte + Lexikon, Suche, schöner Look (iOS 15 kompatibel).
struct KnowledgeHomeView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case products = "Produkte"
        case lexikon = "Lexikon"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .products
    @State private var searchText: String = ""
    @State private var selectedCategory: String = "Alle"

    var body: some View {
        VStack(spacing: 0) {

            // Segmented Control
            Picker("", selection: $mode) {
                ForEach(Mode.allCases) { m in
                    Text(m.rawValue).tag(m)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
            .padding(.horizontal)
            .padding(.top, 8)

            // Kategorie Filter (optional)
            CategoryBar(
                mode: mode,
                searchText: searchText,
                selectedCategory: $selectedCategory
            )
            .padding(.horizontal)
            .padding(.top, 8)

            // Liste
            Group {
                if mode == .products {
                    ProductListView(searchText: searchText, category: selectedCategory)
                } else {
                    LexikonListView(searchText: searchText, category: selectedCategory)
                }
            }
        }
        .navigationTitle("Wissen")
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .always), prompt: "Suchen (Name, Code, Kategorie…)")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if !searchText.isEmpty {
                    Button("Leeren") { searchText = "" }
                }
            }
        }
    }
}

private struct CategoryBar: View {
    let mode: KnowledgeHomeView.Mode
    let searchText: String
    @Binding var selectedCategory: String

    @State private var categories: [String] = ["Alle"]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(categories, id: \.self) { cat in
                    Button(action: { selectedCategory = cat }) {
                        Text(cat)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(selectedCategory == cat ? Color.primary.opacity(0.12) : Color.secondary.opacity(0.08))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.vertical, 2)
        }
        .onAppear { refreshCategories() }
        .onChange(of: mode) {
            selectedCategory = "Alle"
            refreshCategories()
        }
    }

    /// Laedt Kategorien aus Kernel (Brain).
    private func refreshCategories() {
        var set = Set<String>()
        set.insert("Alle")

        if mode == .products {
            KernelProduct.categories().forEach { set.insert($0) }
        } else {
            KernelLexikonEntry.categories().forEach { set.insert($0) }
        }

        categories = Array(set).sorted { a, b in
            if a == "Alle" { return true }
            if b == "Alle" { return false }
            return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
        }
    }
}
