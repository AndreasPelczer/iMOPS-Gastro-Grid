//
//  RezeptEditorView.swift
//  iMOPS-Gastro-Grid
//
//  Der Rezept-Editor (28.11.2026). Hier wird eingetippt, was der
//  Allergen-Aufroller rechnet.
//
//  Die Regel dieser Oberflaeche: sie behauptet nie eine Allergenangabe.
//  Sie zeigt, was sich aus den Zutaten ergibt — und wo eine Luecke ist,
//  zeigt sie die Luecke statt eines Ergebnisses.
//

import SwiftUI

// MARK: - Liste

@available(iOS 17.0, *)
struct RezeptEditorView: View {
    @State private var store = RezeptStore()
    @State private var neuesRezeptName = ""
    @State private var zeigeNeu = false
    @State private var suche = ""

    private var gefiltert: [RezeptUebersicht] {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return store.rezepte }
        return store.rezepte.filter { $0.name.lowercased().contains(q) }
    }

    var body: some View {
        List {
            if store.rezepte.isEmpty {
                ContentUnavailableView {
                    Label("Noch keine Rezepte", systemImage: "list.bullet.rectangle")
                } description: {
                    Text("Lege ein Rezept an und trage seine Zutaten ein. "
                         + "Die Allergene und Zusatzstoffe rechnet der Mops daraus aus.")
                }
            } else {
                Section {
                    ForEach(gefiltert) { r in
                        NavigationLink {
                            RezeptDetailView(rezeptID: r.id, rezeptName: r.name, store: store)
                        } label: {
                            RezeptZeileAnsicht(rezept: r)
                        }
                    }
                } header: {
                    Text("\(store.rezepte.count) Rezepte · "
                         + "\(store.rezepte.filter(\.istVollstaendig).count) vollständig")
                }
            }
        }
        .searchable(text: $suche, prompt: "Rezept suchen")
        .navigationTitle("Rezepte")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { zeigeNeu = true } label: { Label("Neu", systemImage: "plus") }
            }
            // 29.11.2026: der Gast-Ueberblick aus denselben geprueften Ergebnissen
            ToolbarItem(placement: .secondaryAction) {
                NavigationLink {
                    AushangMatrixView()
                } label: {
                    Label("Menü-Matrix", systemImage: "tablecells")
                }
            }
        }
        .alert("Neues Rezept", isPresented: $zeigeNeu) {
            TextField("Name des Gerichts", text: $neuesRezeptName)
            Button("Anlegen") {
                store.neuesRezept(name: neuesRezeptName)
                neuesRezeptName = ""
                store.nurMitZutaten = false
                store.refresh()
            }
            Button("Abbrechen", role: .cancel) { neuesRezeptName = "" }
        } message: {
            Text("Die Zutaten trägst du im nächsten Schritt ein.")
        }
        .onAppear {
            store.nurMitZutaten = false
            store.refresh()
        }
    }
}

// MARK: - Eine Zeile in der Liste

@available(iOS 17.0, *)
private struct RezeptZeileAnsicht: View {
    let rezept: RezeptUebersicht

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: zeichen.name)
                    .foregroundStyle(zeichen.farbe)
                Text(rezept.name).font(.body)
                Spacer()
                Text("\(rezept.anzahlZeilen)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            if let e = rezept.ergebnis {
                Text(e.allergene.isEmpty ? "keine der 14" : e.allergene.joined(separator: " · "))
                    .font(.caption.bold())
                    .foregroundStyle(e.istVollstaendig ? .primary : .secondary)
                if !e.istVollstaendig {
                    Text(e.befundSatz)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                }
            } else {
                Text("keine Zutaten hinterlegt")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            if let ab = rezept.abgleich, !ab.stimmig {
                Text(abgleichText(ab))
                    .font(.caption2.bold())
                    .foregroundStyle(.red)
            }
        }
    }

    private var zeichen: (name: String, farbe: Color) {
        if rezept.ergebnis == nil { return ("circle.dashed", .secondary) }
        if let ab = rezept.abgleich, !ab.stimmig { return ("exclamationmark.triangle.fill", .red) }
        return rezept.istVollstaendig
            ? ("checkmark.seal.fill", .green)
            : ("exclamationmark.circle.fill", .orange)
    }

    private func abgleichText(_ ab: AllergenAufroller.Abgleich) -> String {
        var teile: [String] = []
        if !ab.nurGetippt.isEmpty {
            teile.append("in der Handliste, nicht in den Zutaten: \(ab.nurGetippt.joined(separator: ","))")
        }
        if !ab.nurGerechnet.isEmpty {
            teile.append("aus den Zutaten, nicht in der Handliste: \(ab.nurGerechnet.joined(separator: ","))")
        }
        return "⚠︎ " + teile.joined(separator: " · ")
    }
}

// MARK: - Auswahl fuer das Zuordnen-Blatt
//
// Eigener Typ statt `extension String: Identifiable` — eine globale
// Konformitaet fuer String waere im ganzen Projekt sichtbar und kollidiert
// irgendwann mit einer fremden.

private struct ZutatAuswahl: Identifiable {
    let id = UUID()
    let name: String
}

// MARK: - Detail: Zutaten eintragen

@available(iOS 17.0, *)
struct RezeptDetailView: View {
    let rezeptID: String
    let rezeptName: String
    let store: RezeptStore

    @State private var zeilen: [KernelIngredient] = []
    @State private var ergebnis: AufrollErgebnis?
    @State private var neueZutat = ""
    @State private var neueMenge = ""
    @State private var neueEinheit = ""
    @State private var zuordnenFuer: ZutatAuswahl?

    // 29.11.2026: Portionen. Die Grundmenge gehoert zum Rezept und wird
    // gemerkt. Die Zielmenge ist die Frage von heute und wird NICHT gemerkt —
    // morgen kocht die Kueche fuer eine andere Zahl.
    @State private var grundPortionen = ""
    @State private var gemerktePortionen = ""
    @State private var zielPortionen = ""

    /// Die Zielmenge kann von aussen vorgegeben werden. Ein Auftrag weiss
    /// seine Personenzahl (AuftragChecklistItem.persons) — dann muss sie
    /// hier niemand nochmal eintippen.
    init(rezeptID: String, rezeptName: String, store: RezeptStore,
         zielPortionen: String = "") {
        self.rezeptID = rezeptID
        self.rezeptName = rezeptName
        self.store = store
        _zielPortionen = State(initialValue: zielPortionen)
    }

    var body: some View {
        List {
            befundAbschnitt
            portionenAbschnitt
            hochrechnungAbschnitt

            // 29.11.2026: von hier aus entsteht der Aushang — oder eben nicht.
            Section {
                NavigationLink {
                    AushangView(rezeptID: rezeptID, rezeptName: rezeptName)
                } label: {
                    Label("Aushang erstellen", systemImage: "doc.text")
                }
            }

            Section("Zutaten") {
                ForEach(zeilen) { z in
                    ZutatZeileAnsicht(zutat: z, befund: befund(fuer: z.name)) {
                        zuordnenFuer = ZutatAuswahl(name: z.name)
                    }
                }
                .onDelete { indexe in
                    for i in indexe {
                        let idx = zeilen[i].id.components(separatedBy: ".").last ?? ""
                        store.zutatLoeschen(rezeptID: rezeptID, index: idx)
                    }
                    laden()
                }
            }

            Section("Zutat hinzufügen") {
                TextField("Zutat", text: $neueZutat)
                HStack {
                    TextField("Menge", text: $neueMenge).keyboardType(.decimalPad)
                    TextField("Einheit", text: $neueEinheit).frame(width: 90)
                }
                Button {
                    store.zutatAnhaengen(rezeptID: rezeptID, name: neueZutat,
                                         menge: neueMenge, einheit: neueEinheit)
                    neueZutat = ""; neueMenge = ""; neueEinheit = ""
                    laden()
                } label: {
                    Label("Eintragen", systemImage: "plus.circle.fill")
                }
                .disabled(neueZutat.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle(rezeptName)
        .onAppear(perform: laden)
        .sheet(item: $zuordnenFuer) { auswahl in
            ZuordnenView(zutatName: auswahl.name, store: store) { laden() }
        }
    }

    // MARK: Portionen

    /// Was die Rezeptur hergibt, steht am Rezept. Noch nicht gesicherte
    /// Eingaben zeigen einen Knopf — damit sichtbar ist, was gemerkt wurde.
    private var portionenOffen: Bool {
        grundPortionen.trimmingCharacters(in: .whitespaces)
            != gemerktePortionen.trimmingCharacters(in: .whitespaces)
    }

    @ViewBuilder
    private var portionenAbschnitt: some View {
        Section {
            HStack {
                Text("Rezeptur ergibt")
                Spacer()
                TextField("z. B. 4", text: $grundPortionen)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
                Text("Portionen").foregroundStyle(.secondary)
            }
            if portionenOffen {
                Button {
                    KernelProduct.updateField(id: rezeptID, field: "portionen",
                                              value: grundPortionen
                                                .trimmingCharacters(in: .whitespaces))
                    gemerktePortionen = grundPortionen.trimmingCharacters(in: .whitespaces)
                } label: {
                    Label("Am Rezept merken", systemImage: "tray.and.arrow.down.fill")
                }
            }
            HStack {
                Text("Ich brauche")
                Spacer()
                TextField("z. B. 120", text: $zielPortionen)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 90)
                Text("Portionen").foregroundStyle(.secondary)
            }
        } header: {
            Text("Portionen")
        } footer: {
            Text("Die Portionszahl der Rezeptur wird am Rezept gemerkt. Was du heute "
                 + "brauchst, wird nicht gemerkt — das ist die Frage von heute.")
        }
    }

    // MARK: Hochrechnung

    private var hochrechnung: Hochrechnung? {
        MengenRechner.rechne(
            zeilen: zeilen.map {
                MengenRechner.Zeile(
                    index: $0.id.components(separatedBy: ".").last ?? "",
                    name: $0.name, menge: $0.menge, einheit: $0.einheit)
            },
            grundPortionen: grundPortionen, zielPortionen: zielPortionen)
    }

    @ViewBuilder
    private var hochrechnungAbschnitt: some View {
        if zeilen.isEmpty {
            EmptyView()
        } else if let h = hochrechnung {
            Section {
                ForEach(h.zeilen) { z in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(z.name).font(.body)
                            Spacer()
                            if let neu = z.neueMenge {
                                Text(neu).font(.body.bold().monospacedDigit())
                            } else {
                                Text("nicht gerechnet")
                                    .font(.caption.bold()).foregroundStyle(.orange)
                            }
                        }
                        if let hinweis = z.hinweis {
                            Text(hinweis).font(.caption2).foregroundStyle(.orange)
                        } else {
                            Text("vorher \(z.altText)")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Für \(MengenSchrift.zahlText(h.zielPortionen, stellen: 2)) Portionen "
                     + "· \(h.faktorText)")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(h.befundSatz)
                        .foregroundStyle(h.istLueckenlos ? Color.secondary : Color.orange)
                    if !h.istLueckenlos {
                        Text("Eine Menge, die aussieht wie gerechnet, muss gerechnet "
                             + "sein. Aus „etwas“ macht der Mops keine Zahl.")
                    }
                }
            }
        } else if case .fehlt(let grund) = MengenRechner.faktor(
                    grundPortionen: grundPortionen, zielPortionen: zielPortionen) {
            Section {
                Text(grund).font(.caption).foregroundStyle(.secondary)
            } header: {
                Text("Hochrechnen")
            }
        }
    }

    // MARK: Befund

    @ViewBuilder
    private var befundAbschnitt: some View {
        Section {
            if let e = ergebnis {
                HStack {
                    Image(systemName: e.istVollstaendig ? "checkmark.seal.fill" : "exclamationmark.circle.fill")
                        .foregroundStyle(e.istVollstaendig ? .green : .orange)
                    Text(e.allergene.isEmpty ? "keine der 14 Allergene"
                                             : e.allergene.joined(separator: " · "))
                        .font(.title3.bold())
                }
                if !e.zusatzstoffKlartext.isEmpty {
                    Text(e.zusatzstoffKlartext.joined(separator: ", "))
                        .font(.callout)
                }
                Text(e.befundSatz)
                    .font(.caption)
                    .foregroundStyle(e.istVollstaendig ? Color.secondary : Color.orange)
                if !e.istVollstaendig {
                    Label("Nicht als Aushang verwenden, solange eine Zutat offen ist.",
                          systemImage: "hand.raised.fill")
                        .font(.caption2)
                        .foregroundStyle(.red)
                }
            } else {
                Text("Noch keine Zutaten — es gibt nichts zu rechnen.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        } header: {
            Text("Gerechnet, nicht getippt")
        } footer: {
            Text("Grundlage: § 4 Abs. 4 Nr. 2 LMIDV — die Aufzeichnung über die "
                 + "verwendeten Zutaten. Zusatzstoff-Wortlaut nach § 5 Abs. 1 LMZDV.")
        }
    }

    private func befund(fuer name: String) -> ZutatBefund? {
        ergebnis?.zeilen.first { $0.zutat.name == name }?.befund
    }

    private func laden() {
        zeilen = store.zeilen(rezeptID: rezeptID)
        ergebnis = zeilen.isEmpty ? nil : store.ergebnis(rezeptID: rezeptID)
        let gemerkt = KernelProduct.load(id: rezeptID)?.portionen ?? ""
        gemerktePortionen = gemerkt
        if grundPortionen.isEmpty { grundPortionen = gemerkt }
        store.refresh()
    }
}

// MARK: - Eine Zutatenzeile

@available(iOS 17.0, *)
private struct ZutatZeileAnsicht: View {
    let zutat: KernelIngredient
    let befund: ZutatBefund?
    let zuordnen: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(zutat.name)
                if !zutat.menge.isEmpty || !zutat.einheit.isEmpty {
                    Text("\(zutat.menge) \(zutat.einheit)")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let t = befundText {
                    Text(t).font(.caption2).foregroundStyle(befundFarbe)
                }
            }
            Spacer()
            if brauchtEntscheidung {
                Button("Zuordnen", action: zuordnen)
                    .buttonStyle(.borderless)
                    .font(.caption)
            }
        }
    }

    private var brauchtEntscheidung: Bool {
        switch befund {
        case .erkannt, .none: return false
        default: return true
        }
    }

    private var befundText: String? {
        switch befund {
        case .erkannt(_, let name, let weg): return "✓ \(name) — \(weg.rawValue)"
        case .vorschlag(_, let name): return "? Vorschlag: \(name) — bitte bestätigen"
        case .mehrdeutig(let ids): return "? \(ids.count) Kandidaten — bitte entscheiden"
        case .offen: return "✗ kein Stammsatz"
        case .none: return nil
        }
    }

    private var befundFarbe: Color {
        switch befund {
        case .erkannt: return .secondary
        case .offen: return .red
        default: return .orange
        }
    }
}

// MARK: - Zuordnen

@available(iOS 17.0, *)
private struct ZuordnenView: View {
    let zutatName: String
    let store: RezeptStore
    let fertig: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var kandidaten: [KernelProduct] = []
    @State private var suche = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(kandidaten) { p in
                        Button {
                            store.bestaetige(zutatName: zutatName, produktID: p.id)
                            fertig(); dismiss()
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.name)
                                Text(p.allergene.isEmpty ? "keine Angabe im Stamm" : p.allergene)
                                    .font(.caption)
                                    .foregroundStyle(p.allergene.isEmpty ? Color.orange : Color.secondary)
                            }
                        }
                    }
                } header: {
                    Text("Welches Produkt ist „\(zutatName)“?")
                } footer: {
                    Text("Was du hier bestätigst, wird für diesen Namen nie wieder geraten.")
                }
            }
            .searchable(text: $suche, prompt: "Alle Produkte durchsuchen")
            .navigationTitle("Zuordnen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
            .onAppear(perform: laden)
            .onChange(of: suche) { _, _ in laden() }
        }
    }

    private func laden() {
        let q = suche.trimmingCharacters(in: .whitespaces)
        kandidaten = q.isEmpty
            ? store.kandidaten(fuer: zutatName)
            : KernelProduct.search(text: q, category: "Alle").prefix(40).map { $0 }
    }
}

