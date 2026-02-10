// Paket 1 Phase A: CoreData-frei (KernelProduct statt @FetchRequest<CDProduct>).
import SwiftUI

struct ProductListView: View {
    private let searchText: String
    private let category: String
    private var products: [KernelProduct]

    init(searchText: String, category: String) {
        self.searchText = searchText
        self.category = category
        self.products = KernelProduct.search(text: searchText, category: category)
    }

    var body: some View {
        listBody
            .scrollContentBackground(.hidden)
    }

    private var listBody: some View {
        List {
            if products.isEmpty {
                EmptyStateView(
                    title: "Keine Produkte",
                    subtitle: "Passe Suche oder Kategorie an."
                )
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } else {

                Text("Treffer: \(products.count)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 0, trailing: 16))

                ForEach(products) { product in
                    NavigationLink(destination: ProductKnowledgeDetailView(product: product)) {
                        ProductKnowledgeRow(product: product)
                    }
                    .buttonStyle(.plain)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            KernelProduct.delete(id: product.id)
                        } label: {
                            Label("Loeschen", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
        .padding(.top, 6)
    }
}
