// Paket 1 Phase A: CoreData-frei (Kernel statt CDProduct/CDLexikonEntry).
//
//  KnowledgeDetailRouter.swift
//  iMOPS-Gastro-Grid
//

import SwiftUI

struct KnowledgeDetailRouter: View {
    let item: KnowledgeItem

    var body: some View {
        switch item {
        case .product(let id):
            if let p = KernelProduct.load(id: id) {
                ProductKnowledgeDetailView(product: p)
            } else {
                ContentUnavailableView("Nicht gefunden", systemImage: "exclamationmark.triangle")
            }

        case .lexikon(let id):
            if let e = KernelLexikonEntry.load(id: id) {
                LexikonKnowledgeDetailView(entry: e)
            } else {
                ContentUnavailableView("Nicht gefunden", systemImage: "exclamationmark.triangle")
            }
        }
    }
}
