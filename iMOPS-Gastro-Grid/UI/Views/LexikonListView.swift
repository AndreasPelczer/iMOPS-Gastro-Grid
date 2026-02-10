// Paket 1 Phase A: CoreData-frei (KernelLexikonEntry statt @FetchRequest<CDLexikonEntry>).
import SwiftUI

struct LexikonListView: View {
    private let searchText: String
    private let category: String
    private var entries: [KernelLexikonEntry]

    init(searchText: String, category: String) {
        self.searchText = searchText
        self.category = category
        self.entries = KernelLexikonEntry.search(text: searchText, category: category)
    }

    var body: some View {
        List {
            if entries.isEmpty {
                EmptyStateView(
                    title: "Keine Eintraege",
                    subtitle: "Passe Suche oder Kategorie an."
                )
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } else {

                Text("Treffer: \(entries.count)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 0, trailing: 16))

                ForEach(entries) { e in
                    NavigationLink(destination: LexikonKnowledgeDetailView(entry: e)) {
                        LexikonKnowledgeRow(entry: e)
                    }
                    .buttonStyle(.plain)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            KernelLexikonEntry.delete(id: e.id)
                        } label: {
                            Label("Loeschen", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
        .padding(.top, 6)
    }
}
