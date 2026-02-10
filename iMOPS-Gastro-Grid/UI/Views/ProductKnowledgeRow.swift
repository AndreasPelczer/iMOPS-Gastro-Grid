// Paket 1 Phase A: CoreData-frei (KernelProduct statt CDProduct).
import SwiftUI

struct ProductKnowledgeRow: View {
    let product: KernelProduct

    var body: some View {
        HStack(spacing: 12) {
            // Icon Block
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.blue.opacity(0.12))
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.blue)
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 4) {
                Text(product.name.isEmpty ? "Unbenannt" : product.name)
                    .font(.headline)
                    .foregroundColor(.primary)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    if !product.kategorie.isEmpty {
                        Badge(text: product.kategorie, systemImage: "tag.fill")
                    }
                    if !product.dataSource.isEmpty {
                        Badge(text: product.dataSource, systemImage: "bolt.fill")
                    }
                }
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.secondary)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(UIColor.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .padding(.horizontal)
        .padding(.vertical, 4)
    }
}
