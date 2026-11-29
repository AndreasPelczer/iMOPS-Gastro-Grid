//
//  EtikettScannerView.swift
//  iMOPS-Gastro-Grid
//
//  Foto vom Lieferanten-Etikett -> Vorschlag -> Mensch kreuzt an -> Stammsatz
//  mit Beleg (29.11.2026).
//
//  Die Regel dieser Oberflaeche, wie ueberall im Allergenpfad:
//  der Mops schlaegt vor, der Mensch bestaetigt. Es gibt keinen Knopf,
//  der eine Deklaration ohne Haken schreibt. Und nichts faellt still weg —
//  was sich im Stamm aendert, steht vor dem Speichern sichtbar da.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@available(iOS 17.0, *)
struct EtikettScannerView: View {
    @Environment(AppSession.self) private var session

    @State private var produkt: KernelProduct?
    @State private var zeigeZutatWahl = false

    /// Mit einer Zutat geoeffnet (z. B. aus dem Zutatenstamm) oder leer.
    init(produkt: KernelProduct? = nil) {
        _produkt = State(initialValue: produkt)
    }

    @State private var bild: UIImage?
    @State private var zeigeKamera = false
    @State private var zeigeGalerie = false

    @State private var laeuft = false
    @State private var rohtext = ""
    @State private var befund: EtikettBefund?
    @State private var fehler: String?

    @State private var gewaehlt: Set<String> = []
    @State private var zeigeAlleCodes = false
    @State private var gespeichert: EtikettBelegSatz?

    private var vorher: [String] {
        EtikettBeleg.codes(aus: produkt?.allergene ?? "")
    }
    private var unterschied: EtikettUnterschied {
        EtikettBeleg.unterschied(vorher: vorher, bestaetigt: Array(gewaehlt))
    }

    var body: some View {
        List {
            zutatAbschnitt
            fotoAbschnitt
            if laeuft {
                Section { HStack { ProgressView(); Text("liest das Etikett …").padding(.leading, 6) } }
            }
            if let befund { vorschlagAbschnitt(befund) }
            if befund != nil, produkt != nil { uebernahmeAbschnitt }
            if !rohtext.isEmpty { rohtextAbschnitt }
            if let p = produkt { belegAbschnitt(p) }
        }
        .navigationTitle("Etikett lesen")
        .sheet(isPresented: $zeigeZutatWahl) {
            ZutatWahlView { gewaehltesProdukt in
                produkt = gewaehltesProdukt
                gewaehlt = []
                zeigeZutatWahl = false
            }
        }
        #if !targetEnvironment(macCatalyst)
        .sheet(isPresented: $zeigeKamera) { RCACameraView(image: $bild) }
        #endif
        .sheet(isPresented: $zeigeGalerie) { RCAPhotoPicker(image: $bild) }
        .onChange(of: bild) { _, neu in if let neu { lies(neu) } }
        .alert("Das hat nicht geklappt", isPresented: Binding(
            get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("Ok", role: .cancel) { fehler = nil }
        } message: { Text(fehler ?? "") }
    }

    // MARK: Zutat

    private var zutatAbschnitt: some View {
        Section("Zu welcher Zutat gehoert das Etikett?") {
            if let p = produkt {
                VStack(alignment: .leading, spacing: 4) {
                    Text(p.name).font(.body)
                    if EtikettBeleg.istDeklariert(p.allergene) {
                        Text("im Stamm: \(p.allergene)")
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Label("im Stamm steht noch nichts — unbekannt, nicht „keine\"",
                              systemImage: "questionmark.circle")
                            .font(.caption).foregroundStyle(.orange)
                    }
                }
                Button("Andere Zutat wählen") { zeigeZutatWahl = true }
            } else {
                Button { zeigeZutatWahl = true } label: {
                    Label("Zutat wählen", systemImage: "magnifyingglass")
                }
            }
        }
    }

    // MARK: Foto

    private var fotoAbschnitt: some View {
        Section("Etikett") {
            if let bild {
                Image(uiImage: bild)
                    .resizable().scaledToFit()
                    .frame(maxHeight: 220)
                    .accessibilityLabel("Foto des Etiketts")
            }
            #if !targetEnvironment(macCatalyst)
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button { zeigeKamera = true } label: {
                    Label(bild == nil ? "Foto aufnehmen" : "Neues Foto", systemImage: "camera")
                }
            }
            #endif
            Button { zeigeGalerie = true } label: {
                Label("Aus den Fotos wählen", systemImage: "photo.on.rectangle")
            }
        }
    }

    // MARK: Vorschlag

    @ViewBuilder
    private func vorschlagAbschnitt(_ b: EtikettBefund) -> some View {
        Section {
            Text(b.satz).font(.callout)
            ForEach(Allergen.allCases, id: \.self) { a in
                if b.codes.contains(a.rawValue) || gewaehlt.contains(a.rawValue) {
                    codeZeile(a, funde: b.funde.filter { $0.code == a.rawValue })
                }
            }
            if !b.hervorhebungBrauchbar {
                Label("Auf diesem Etikett ist nichts hervorgehoben. Art. 21 Abs. 1 b LMIV "
                      + "verlangt die Hervorhebung — lies das Zutatenverzeichnis selbst nach.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption).foregroundStyle(.orange)
            }
            if !b.offeneHervorhebungen.isEmpty {
                Label("Hervorgehoben, aber nicht zugeordnet: "
                      + b.offeneHervorhebungen.joined(separator: ", "),
                      systemImage: "questionmark.diamond")
                    .font(.caption).foregroundStyle(.orange)
            }
            DisclosureGroup("Weiteres Allergen von Hand ergänzen", isExpanded: $zeigeAlleCodes) {
                ForEach(Allergen.allCases, id: \.self) { a in
                    if !b.codes.contains(a.rawValue) {
                        Toggle(isOn: binding(a.rawValue)) {
                            Text("\(a.rawValue) — \(a.name)").font(.callout)
                        }
                    }
                }
            }
            .font(.caption)
        } header: {
            Text("Vorschlag — nichts davon gilt, bevor du es ankreuzt")
        } footer: {
            Text("Der Leser arbeitet auf dem Gerät, ohne Netz. Er schlägt vor, "
                 + "was er im Text findet; die Verantwortung für den Haken bleibt bei dir.")
        }
    }

    private func codeZeile(_ a: Allergen, funde: [EtikettFund]) -> some View {
        Toggle(isOn: binding(a.rawValue)) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(a.rawValue) — \(a.name)").font(.body)
                ForEach(funde.indices, id: \.self) { i in
                    let f = funde[i]
                    Text("„\(f.gefunden)\" · \(f.weg == .hervorgehoben ? "hervorgehoben" : "nur im Text")")
                        .font(.caption2)
                        .foregroundStyle(f.weg == .hervorgehoben ? Color.secondary : Color.orange)
                }
            }
        }
    }

    private func binding(_ code: String) -> Binding<Bool> {
        Binding(get: { gewaehlt.contains(code) },
                set: { an in if an { gewaehlt.insert(code) } else { gewaehlt.remove(code) } })
    }

    // MARK: Uebernahme

    private var uebernahmeAbschnitt: some View {
        Section("In den Zutatenstamm übernehmen") {
            if let g = gespeichert {
                Label("Gespeichert am \(g.datum.prefix(10)) · Beleg \(g.id)",
                      systemImage: "checkmark.seal.fill")
                    .font(.callout).foregroundStyle(.green)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("vorher: \(vorher.isEmpty ? "—" : vorher.joined(separator: ", "))")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("nachher: \(gewaehlt.isEmpty ? "Keine" : gewaehlt.sorted().joined(separator: ", "))")
                        .font(.caption.bold())
                    if !unterschied.faelltWeg.isEmpty {
                        Label("fällt weg: \(unterschied.faelltWeg.joined(separator: ", "))",
                              systemImage: "minus.circle.fill")
                            .font(.caption).foregroundStyle(.red)
                    }
                    if !unterschied.kommtDazu.isEmpty {
                        Label("kommt dazu: \(unterschied.kommtDazu.joined(separator: ", "))",
                              systemImage: "plus.circle.fill")
                            .font(.caption).foregroundStyle(.green)
                    }
                    if gewaehlt.isEmpty {
                        Text("Ohne Haken wird „Keine\" eingetragen — das ist eine Aussage, "
                             + "keine Lücke. Nur ankreuzen, wenn du das Etikett gelesen hast.")
                            .font(.caption2).foregroundStyle(.orange)
                    }
                }
                Button {
                    uebernehmen()
                } label: {
                    Label("Bestätigen und mit Beleg speichern", systemImage: "square.and.arrow.down")
                }
                .disabled(produkt == nil)
            }
        }
    }

    // MARK: Rohtext + Belege

    private var rohtextAbschnitt: some View {
        Section {
            DisclosureGroup("Erkannter Text") {
                Text(rohtext).font(.caption.monospaced()).textSelection(.enabled)
            }
        }
    }

    private func belegAbschnitt(_ p: KernelProduct) -> some View {
        let belege = EtikettBeleg.belege(produktID: p.id)
        return Group {
            if !belege.isEmpty {
                Section("Frühere Belege") {
                    ForEach(belege) { b in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(b.datum.prefix(10)) · \(b.von)").font(.caption.bold())
                            Text("\(b.vorher.isEmpty ? "—" : b.vorher.joined(separator: ","))"
                                 + " → \(b.nachher.isEmpty ? "Keine" : b.nachher.joined(separator: ","))")
                                .font(.caption2)
                            if !b.bildDatei.isEmpty {
                                Label("Foto liegt bei", systemImage: "photo")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Tun

    private func lies(_ neuesBild: UIImage) {
        laeuft = true
        befund = nil
        gespeichert = nil
        EtikettScanner.lies(bild: neuesBild) { ergebnis in
            DispatchQueue.main.async {
                laeuft = false
                switch ergebnis {
                case .failure(let f):
                    fehler = "\(f)"
                case .success(let (text, b)):
                    rohtext = text
                    befund = b
                    // Vorschlag vorangekreuzt — aber sichtbar als Vorschlag.
                    gewaehlt = Set(b.codes)
                }
            }
        }
    }

    private func uebernehmen() {
        guard let p = produkt, let b = befund else { return }
        let daten = bild?.jpegData(compressionQuality: 0.7)
        gespeichert = EtikettBeleg.bestaetigen(
            produktID: p.id,
            bestaetigteCodes: Array(gewaehlt),
            von: session.currentUserName ?? "unbekannt",
            rohtext: rohtext,
            hervorhebungBrauchbar: b.hervorhebungBrauchbar,
            offeneHervorhebungen: b.offeneHervorhebungen,
            bildDaten: daten)
        if gespeichert == nil { fehler = "Der Stammsatz konnte nicht geschrieben werden." }
        else { produkt = KernelProduct.load(id: p.id) }
    }
}

// MARK: - Zutat suchen

@available(iOS 17.0, *)
private struct ZutatWahlView: View {
    let gewaehlt: (KernelProduct) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var suche = ""
    @State private var treffer: [KernelProduct] = []

    var body: some View {
        NavigationStack {
            List(treffer) { p in
                Button {
                    gewaehlt(p)
                    dismiss()
                } label: {
                    VStack(alignment: .leading) {
                        Text(p.name)
                        Text(p.allergene.isEmpty ? "noch nichts im Stamm" : p.allergene)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $suche, prompt: "Zutat suchen")
            .onChange(of: suche) { _, neu in suchen(neu) }
            .onAppear { suchen("") }
            .navigationTitle("Zutat wählen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
    }

    private func suchen(_ text: String) {
        let alle = text.trimmingCharacters(in: .whitespaces).isEmpty
            ? KernelProduct.loadAll()
            : KernelProduct.search(text: text, category: "")
        treffer = Array(alle.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }.prefix(200))
    }
}
