// Paket 1 Phase A: CoreData-frei (KernelProduct + KernelLexikonEntry).
import SwiftUI

// MARK: - Pinned Products

struct PinnedProductsSection: View {
    private let productIDs: [String]
    private let products: [String: KernelProduct]

    init(productIDs: [String]) {
        self.productIDs = productIDs
        self.products = KernelProduct.loadByIDs(productIDs)
    }

    var body: some View {
        if productIDs.isEmpty { return AnyView(EmptyView()) }

        return AnyView(
            VStack(alignment: .leading, spacing: 8) {
                Text("Gepinnte Produkte")
                    .font(.headline)

                ForEach(productIDs, id: \.self) { id in
                    if let product = products[id] {
                        NavigationLink {
                            ProductKnowledgeDetailView(product: product)
                        } label: {
                            ProductKnowledgeRow(product: product)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("Produkt nicht gefunden: \(id)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        )
    }
}

// MARK: - Pinned Lexikon

struct PinnedLexikonSection: View {
    private let codes: [String]
    private let entries: [String: KernelLexikonEntry]

    init(codes: [String]) {
        self.codes = codes
        self.entries = KernelLexikonEntry.loadByCodes(codes)
    }

    var body: some View {
        if codes.isEmpty { return AnyView(EmptyView()) }

        return AnyView(
            VStack(alignment: .leading, spacing: 8) {
                Text("Gepinntes Lexikon")
                    .font(.headline)

                ForEach(codes, id: \.self) { code in
                    if let entry = entries[code] {
                        NavigationLink {
                            LexikonKnowledgeDetailView(entry: entry)
                        } label: {
                            LexikonKnowledgeRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text("Lexikon-Eintrag nicht gefunden: \(code)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        )
    }
}
