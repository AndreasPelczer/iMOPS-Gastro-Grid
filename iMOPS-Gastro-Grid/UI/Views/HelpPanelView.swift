//
//  HelpPanelView.swift
//  iMOPS-Gastro-Grid
//
//  Phase E: In-App Hilfe.
//  FAQ, Anleitungen und Schnellhilfe fuer alle Rollen.
//
//  Struktur:
//  - Schnellhilfe (haeufigste Aktionen)
//  - FAQ nach Kategorien
//  - Kontakt & Support
//
//  Kann als .sheet() von ueberall aufgerufen werden.
//

import SwiftUI

@available(iOS 17.0, *)
struct HelpPanelView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var expandedCategory: String?

    var body: some View {
        NavigationStack {
            List {
                // Schnellhilfe
                Section {
                    ForEach(quickActions) { action in
                        HStack(spacing: 12) {
                            Image(systemName: action.icon)
                                .foregroundStyle(action.color)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(action.title)
                                    .font(.subheadline.bold())
                                Text(action.detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    Label("Schnellhilfe", systemImage: "bolt.fill")
                }

                // FAQ Kategorien
                ForEach(faqCategories) { category in
                    Section {
                        ForEach(filteredFAQs(in: category)) { faq in
                            DisclosureGroup {
                                Text(faq.answer)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.vertical, 4)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "questionmark.circle")
                                        .foregroundStyle(category.color)
                                        .font(.caption)
                                    Text(faq.question)
                                        .font(.subheadline)
                                }
                            }
                        }
                    } header: {
                        Label(category.title, systemImage: category.icon)
                    }
                }

                // Tour neu starten
                Section {
                    Button {
                        TheBrain.shared.kill("^TOUR.COMPLETED", audit: false)
                        TheBrain.shared.kill("^TOUR.STEP", audit: false)
                        dismiss()
                    } label: {
                        Label("Guided Tour neu starten", systemImage: "arrow.counterclockwise")
                    }
                } header: {
                    Label("Tour", systemImage: "figure.walk")
                } footer: {
                    Text("Startet die Schritt-fuer-Schritt Einfuehrung erneut.")
                }

                // Versionsinfo
                Section {
                    LabeledContent("Version") {
                        Text(HACCPExporter.iMOPSVersion)
                            .font(.caption.monospaced())
                    }
                    LabeledContent("Schema") {
                        Text("\(TheBrain.schemaVersion)")
                            .font(.caption.monospaced())
                    }
                } header: {
                    Label("System", systemImage: "info.circle")
                }
            }
            .navigationTitle("Hilfe")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Suche in der Hilfe...")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }

    // MARK: - Filtering

    private func filteredFAQs(in category: FAQCategory) -> [FAQItem] {
        if searchText.isEmpty {
            return category.items
        }
        let query = searchText.lowercased()
        return category.items.filter {
            $0.question.lowercased().contains(query) || $0.answer.lowercased().contains(query)
        }
    }

    // MARK: - Quick Actions

    private var quickActions: [QuickAction] {
        [
            QuickAction(icon: "thermometer.medium", color: .blue, title: "Temperatur erfassen",
                        detail: "Dashboard > '+' > Temperatur. Ort waehlen, Wert eingeben, speichern."),
            QuickAction(icon: "sparkles", color: .cyan, title: "Reinigung eintragen",
                        detail: "Dashboard > '+' > Reinigung. Bereich, Mittel, Durchfuehrung + Kontrolle."),
            QuickAction(icon: "doc.text.fill", color: .purple, title: "Tagesbericht exportieren",
                        detail: "Audit > Export > Tagesbericht (PDF oder Text). Wird automatisch versiegelt."),
            QuickAction(icon: "checkmark.shield.fill", color: .green, title: "Integritaet pruefen",
                        detail: "Audit > Integritaet. Verifiziert die gesamte Daten-Chain auf Manipulationen."),
            QuickAction(icon: "arrow.up.doc", color: .orange, title: "Backup erstellen",
                        detail: "Settings > Datensicherung > Backup erstellen. Per AirDrop oder Files teilen."),
        ]
    }

    // MARK: - FAQ Data

    private var faqCategories: [FAQCategory] {
        [
            FAQCategory(title: "Temperatur", icon: "thermometer.medium", color: .blue, items: [
                FAQItem(question: "Welche Grenzwerte gelten?",
                        answer: "CCP-01 Kerntemperatur: mind. 72 C (z.B. Fleisch, Gefluegel).\nCCP-02 Kuehlung: max. 7 C (Kuehlraum, Kuehltheke).\nBei Abweichung wird automatisch eine Warnung erzeugt und eine Korrekturmassnahme verlangt."),
                FAQItem(question: "Was tun bei Temperatur-Abweichung?",
                        answer: "1. Sofort Korrekturmassnahme einleiten (z.B. Kuehlgeraet pruefen)\n2. Massnahme im Messprotokoll dokumentieren\n3. Ware pruefen: Sensorik, Geruch, Aussehen\n4. Bei Gefahr: Ware sperren und entsorgen\n5. Vorgesetzten informieren"),
                FAQItem(question: "Wie oft muss ich messen?",
                        answer: "Kuehlung: mind. 2x taeglich (morgens + nachmittags).\nKerntemperatur: bei jeder Zubereitung von Fleisch, Gefluegel, Fisch.\nWareneingang: bei jeder Lieferung."),
            ]),
            FAQCategory(title: "Reinigung", icon: "sparkles", color: .cyan, items: [
                FAQItem(question: "Was bedeutet 4-Augen-Prinzip?",
                        answer: "Zwei Personen muessen die Reinigung bestaetigen:\n1. Durchfuehrende Person: Reinigung ausfuehren und eintragen\n2. Kontrollierende Person: Ergebnis pruefen und bestaetigen\nBeide werden im Audit-Trail dokumentiert."),
                FAQItem(question: "Welche Bereiche muessen dokumentiert werden?",
                        answer: "Alle lebensmittelrelevanten Bereiche:\n- Kueche (Arbeitsflaechen, Geraete, Boeden)\n- Lager (Kuehlraum, Trocken, Tiefkuehl)\n- Ausschank / Theke\n- Sanitaer (Personal-WC, Umkleiden)\n- Muellbereich"),
            ]),
            FAQCategory(title: "Export & Audit", icon: "checkmark.shield", color: .green, items: [
                FAQItem(question: "Was ist der Seal-Hash?",
                        answer: "Jeder Export wird mit SHA-256 versiegelt. Der Hash beweist, dass der Export nicht nachtraeglich veraendert wurde. Pruefer koennen den Hash verifizieren."),
                FAQItem(question: "Welches Format fuer den Pruefer?",
                        answer: "PDF: Fuer Behoerden (TUeV, DEKRA, Veterinaeramt) — druckfertiges A4.\nCSV: Fuer Buchhalter und Tabellenkalkulation.\nJSON: Fuer IT-Integration und API-Anbindung."),
                FAQItem(question: "Wie beweise ich Manipulationsfreiheit?",
                        answer: "iMOPS fuehrt eine Blockchain-aehnliche Hash-Chain im Audit-Trail. Jeder Eintrag referenziert den Hash des Vorgaengers. Eine nachtraegliche Aenderung wuerde die Chain brechen — sofort erkennbar bei der Integritaetspruefung."),
            ]),
            FAQCategory(title: "Backup & Daten", icon: "externaldrive", color: .orange, items: [
                FAQItem(question: "Wie oft sollte ich ein Backup machen?",
                        answer: "Empfehlung: taeglich oder mindestens woechentlich.\nBackups koennen via AirDrop, Files-App, iCloud oder Mail gesichert werden."),
                FAQItem(question: "Was passiert bei der Wiederherstellung?",
                        answer: "ACHTUNG: Alle aktuellen Daten werden durch das Backup ersetzt.\n1. Backup-Datei auswaehlen (.json)\n2. Validierung: Format, Checksum, Schema-Version\n3. Doppelte Bestaetigung\n4. Daten werden eingespielt, Brain wird neu aufgebaut"),
            ]),
        ]
    }
}

// MARK: - Data Models

private struct QuickAction: Identifiable {
    let id = UUID()
    let icon: String
    let color: Color
    let title: String
    let detail: String
}

private struct FAQCategory: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    let color: Color
    let items: [FAQItem]
}

private struct FAQItem: Identifiable {
    let id = UUID()
    let question: String
    let answer: String
}
