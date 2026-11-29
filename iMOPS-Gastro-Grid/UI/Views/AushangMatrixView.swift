//
//  AushangMatrixView.swift
//  iMOPS-Gastro-Grid
//
//  Hier stellt die Küche zusammen, was heute am Buffet hängt (29.11.2026).
//
//  Die Liste zeigt ausdrücklich auch die Gerichte, die NICHT auf den Aushang
//  dürfen, mit dem Grund daneben. Das ist kein Mangel der Ansicht, das ist
//  ihr Zweck: so sieht der Küchenchef seine Arbeitsliste, statt sich zu
//  wundern, warum ein Gericht fehlt.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@available(iOS 17.0, *)
struct AushangMatrixView: View {

    @Environment(AppSession.self) private var session

    @State private var kandidaten: [Kandidat] = []
    @State private var gewaehlt: Set<String> = []
    @State private var betrieb = ""
    @State private var anschrift = ""
    @State private var zeigeTeilen = false
    @State private var pdfDaten: Data?

    struct Kandidat: Identifiable {
        let ergebnis: AufrollErgebnis
        let abgezeichnetVon: String?
        var id: String { ergebnis.rezeptID }
        var darfAufsBlatt: Bool {
            ergebnis.istVollstaendig && !(abgezeichnetVon ?? "").isEmpty
        }
    }

    private var gewaehlteKandidaten: [Kandidat] {
        kandidaten.filter { gewaehlt.contains($0.id) }
    }

    private var matrix: AushangMatrix {
        AushangMatrixBauer.baue(
            gerichte: gewaehlteKandidaten.map {
                .init(ergebnis: $0.ergebnis, abgezeichnetVon: $0.abgezeichnetVon)
            },
            betrieb: betrieb, anschrift: anschrift, stand: heute())
    }

    var body: some View {
        List {
            if betrieb.isEmpty || anschrift.isEmpty {
                Section {
                    Label("Betrieb und Anschrift fehlen — einmal in einem Einzelblatt "
                          + "eintragen, dann stehen sie auch hier.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                }
            }

            freigegebenAbschnitt
            inPruefungAbschnitt

            #if canImport(UIKit)
            Section {
                Button {
                    pdfDaten = AushangMatrixPDFExporter.erzeuge(
                        matrix,
                        freigabeVon: session.currentUserName ?? "Küchenleitung",
                        freigabeAm: heute())
                    zeigeTeilen = true
                } label: {
                    Label("Matrix als PDF (\(gewaehlt.count) Gerichte)",
                          systemImage: "tablecells")
                }
                .disabled(gewaehlt.isEmpty || betrieb.isEmpty || anschrift.isEmpty)
            } footer: {
                Text("Die Matrix ist der Überblick für den Gast. Die Aufzeichnung für die "
                     + "Kontrolle bleibt das Einzelblatt je Gericht (§ 4 Abs. 4 Nr. 2 LMIDV) — "
                     + "die Matrix sagt nie mehr, als dort steht.")
            }
            #endif
        }
        .navigationTitle("Menü-Matrix")
        .onAppear(perform: laden)
        #if canImport(UIKit)
        .sheet(isPresented: $zeigeTeilen) {
            if let daten = pdfDaten { PDFShareSheet(data: daten) }
        }
        #endif
    }

    // MARK: Abschnitte

    @ViewBuilder
    private var freigegebenAbschnitt: some View {
        let frei = kandidaten.filter(\.darfAufsBlatt)
        Section {
            if frei.isEmpty {
                Text("Noch kein Gericht ist lückenlos gerechnet und abgezeichnet.")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                ForEach(frei) { k in
                    Button {
                        if gewaehlt.contains(k.id) { gewaehlt.remove(k.id) }
                        else { gewaehlt.insert(k.id) }
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: gewaehlt.contains(k.id)
                                  ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(gewaehlt.contains(k.id) ? Color.accentColor : Color.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(k.ergebnis.rezeptName).font(.body)
                                Text(k.ergebnis.allergene.isEmpty
                                     ? "keines der 14"
                                     : k.ergebnis.allergene.joined(separator: " · "))
                                    .font(.caption.bold()).foregroundStyle(.secondary)
                                if let von = k.abgezeichnetVon {
                                    Text("freigegeben von \(von)")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        } header: {
            Text("Kann auf den Aushang")
        }
    }

    @ViewBuilder
    private var inPruefungAbschnitt: some View {
        let offen = kandidaten.filter { !$0.darfAufsBlatt }
        if !offen.isEmpty {
            Section {
                ForEach(offen) { k in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.ergebnis.rezeptName).font(.body)
                        Text(grund(k)).font(.caption).foregroundStyle(.orange)
                    }
                }
            } header: {
                Text("In Prüfung — \(offen.count)")
            } footer: {
                Text("Diese Gerichte erscheinen auf dem Aushang nicht mit Strichen, sondern "
                     + "gar nicht. Ein Strich in einer Allergenspalte heißt „enthält nicht“ — "
                     + "das darf er nur sagen, wenn es jemand geprüft hat.")
            }
        }
    }

    private func grund(_ k: Kandidat) -> String {
        if !k.ergebnis.istVollstaendig { return k.ergebnis.befundSatz }
        return "Noch nicht abgezeichnet."
    }

    // MARK: Laden

    private func laden() {
        let brain = TheBrain.shared
        betrieb = brain.get("^BETRIEB.NAME") ?? ""
        anschrift = brain.get("^BETRIEB.ANSCHRIFT") ?? ""

        let store = RezeptStore()
        store.nurMitZutaten = true
        store.refresh()

        kandidaten = store.rezepte.compactMap { uebersicht in
            guard let e = AllergenAufrollBruecke.rolleAuf(rezeptID: uebersicht.id,
                                                          schreiben: false) else { return nil }
            let u = AllergenAufrollBruecke.unterschrift(rezeptID: uebersicht.id, zu: e)
            let gueltig = (u?.istHinfaellig == false) ? u?.von : nil
            return Kandidat(ergebnis: e, abgezeichnetVon: gueltig)
        }
        // Was darf, ist beim Öffnen angehakt — der Rest steht darunter als Arbeitsliste.
        gewaehlt = Set(kandidaten.filter(\.darfAufsBlatt).map(\.id))
    }

    private func heute() -> String {
        let f = DateFormatter()
        f.dateFormat = "dd.MM.yyyy"
        return f.string(from: Date())
    }
}
