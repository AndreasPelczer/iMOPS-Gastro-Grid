//
//  AushangView.swift
//  iMOPS-Gastro-Grid
//
//  Der Bildschirm, an dem aus einem gerechneten Rezept ein Aushang wird —
//  oder eben keiner (29.11.2026).
//
//  Diese Ansicht hat mit Absicht KEINEN Knopf, der eine Lücke übergeht.
//  Ist das Ergebnis unvollständig, steht hier der Grund und sonst nichts:
//  kein graues Blatt, kein Platzhalter, keine Vorschau "nur zur Ansicht".
//  Ein unvollständiger Aushang ist rechtlich wertlos — ihn trotzdem zu
//  zeigen wäre eine Einladung, ihn zu benutzen.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

@available(iOS 17.0, *)
struct AushangView: View {
    let rezeptID: String
    let rezeptName: String

    @Environment(AppSession.self) private var session

    @State private var ergebnis: AufrollErgebnis?
    @State private var unterschrift: (von: String, am: String, istHinfaellig: Bool)?
    @State private var betrieb = ""
    @State private var anschrift = ""
    @State private var zeigeTeilen = false
    @State private var pdfDaten: Data?

    private var kopf: AushangKopf {
        AushangKopf(betrieb: betrieb, anschrift: anschrift,
                    gericht: rezeptName, rezeptfassung: rezeptID,
                    stand: heute(), geprueftVon: gueltigeUnterschrift?.von ?? "",
                    geprueftAm: lesbaresDatum(gueltigeUnterschrift?.am ?? ""))
    }

    /// Eine hinfällige Unterschrift ist keine.
    private var gueltigeUnterschrift: (von: String, am: String, istHinfaellig: Bool)? {
        guard let u = unterschrift, !u.istHinfaellig else { return nil }
        return u
    }

    private var blattOderSperre: AushangErgebnis? {
        guard let e = ergebnis else { return nil }
        return AushangBauer.baue(ergebnis: e, kopf: kopf)
    }

    var body: some View {
        List {
            unterschriftAbschnitt
            betriebAbschnitt

            switch blattOderSperre {
            case .none:
                Section { Text("Für dieses Gericht sind keine Zutaten hinterlegt — es gibt nichts zu rechnen.")
                        .font(.callout).foregroundStyle(.secondary) }
            case .gesperrt(let grund):
                sperrAbschnitt(grund)
            case .blatt(let blatt):
                blattAbschnitt(blatt)
            }
        }
        .navigationTitle("Aushang")
        .onAppear(perform: laden)
        #if canImport(UIKit)
        .sheet(isPresented: $zeigeTeilen) {
            if let daten = pdfDaten { PDFShareSheet(data: daten) }
        }
        #endif
    }

    // MARK: Unterschrift

    private var unterschriftAbschnitt: some View {
        Section {
            if let u = unterschrift, !u.istHinfaellig {
                Label("Abgezeichnet von \(u.von) am \(lesbaresDatum(u.am))",
                      systemImage: "checkmark.seal.fill")
                    .font(.callout).foregroundStyle(.green)
                Button("Abzeichnung zurücknehmen", role: .destructive) {
                    AllergenAufrollBruecke.unterschriftLoeschen(rezeptID: rezeptID)
                    laden()
                }
            } else {
                if let u = unterschrift, u.istHinfaellig {
                    Label("Die Abzeichnung von \(u.von) ist hinfällig — das Rezept hat sich "
                          + "seitdem geändert. Bitte neu prüfen und abzeichnen.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(.orange)
                }
                Button {
                    AllergenAufrollBruecke.zeichneAb(rezeptID: rezeptID,
                                                     von: session.currentUserName ?? "")
                    laden()
                } label: {
                    Label("Ich habe geprüft und zeichne ab", systemImage: "signature")
                }
                .disabled((session.currentUserName ?? "").isEmpty)
            }
        } header: {
            Text("Prüf-Unterschrift")
        } footer: {
            Text("§ 4 Abs. 4 LMIDV — die Aufzeichnung braucht einen Verantwortlichen. "
                 + "Die Unterschrift gilt für den gerechneten Stand; ändert sich eine Zutat, "
                 + "verfällt sie.")
        }
    }

    // MARK: Betrieb

    @ViewBuilder
    private var betriebAbschnitt: some View {
        if betrieb.isEmpty || anschrift.isEmpty {
            Section {
                TextField("Name des Betriebs", text: $betrieb)
                TextField("Straße, PLZ Ort", text: $anschrift)
                Button("Betriebsangaben sichern") {
                    let brain = TheBrain.shared
                    brain.set("^BETRIEB.NAME", betrieb.trimmingCharacters(in: .whitespaces))
                    brain.set("^BETRIEB.ANSCHRIFT", anschrift.trimmingCharacters(in: .whitespaces))
                }
                .disabled(betrieb.trimmingCharacters(in: .whitespaces).isEmpty
                          || anschrift.trimmingCharacters(in: .whitespaces).isEmpty)
            } header: {
                Text("Verantwortlicher Betrieb")
            } footer: {
                Text("Art. 8 LMIV — Name und Anschrift gehören auf jedes Blatt. "
                     + "Einmal eintragen, dann steht es überall.")
            }
        }
    }

    // MARK: Gesperrt

    private func sperrAbschnitt(_ grund: String) -> some View {
        Section {
            Label("Kein Aushang", systemImage: "hand.raised.fill")
                .font(.headline).foregroundStyle(.red)
            Text(grund).font(.callout)
        } footer: {
            Text("Hier entsteht absichtlich kein Blatt — auch keins zur Ansicht. "
                 + "Ein unvollständiger Aushang ist rechtlich wertlos, und ein Blatt, "
                 + "das herumliegt, wird irgendwann benutzt.")
        }
    }

    // MARK: Das Blatt

    @ViewBuilder
    private func blattAbschnitt(_ blatt: AushangBlatt) -> some View {
        Section("Enthält") {
            if blatt.allergene.isEmpty {
                Text("keines der 14 kennzeichnungspflichtigen Allergene").font(.body.bold())
            } else {
                ForEach(blatt.allergene, id: \.code) { a in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(a.code).font(.body.bold().monospaced())
                            Text(a.text).font(.body.bold())
                        }
                        if a.ausSchwefelung {
                            Text("aus der Schwefelung (Kennzahl 5)")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }

        Section("Zusatzstoffe") {
            if blatt.zusatzstoffe.isEmpty {
                Text("keine kennzeichnungspflichtigen Zusatzstoffe")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                ForEach(blatt.zusatzstoffe, id: \.self) { Text($0).font(.callout) }
            }
            ForEach(blatt.weitereHinweise, id: \.self) { h in
                Text("\(h) — nicht zugeordnet, von Hand prüfen")
                    .font(.caption).foregroundStyle(.orange)
            }
        }

        Section("Verwendete Zutaten") {
            ForEach(blatt.zutaten, id: \.name) { z in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(z.name).font(.callout)
                        if !z.menge.isEmpty {
                            Text("\(z.menge) \(z.einheit)").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    Text(z.codes.joined(separator: ", "))
                        .font(.caption.monospaced()).foregroundStyle(.secondary)
                }
            }
        }

        #if canImport(UIKit)
        Section {
            Button {
                pdfDaten = AushangPDFExporter.erzeuge(blatt)
                zeigeTeilen = true
            } label: {
                Label("Als PDF drucken oder teilen", systemImage: "square.and.arrow.up")
            }
        } footer: {
            Text("Das Blatt trägt den vollen Wortlaut nach Anhang II LMIV, die Zusatzstoffe "
                 + "im Klartext nach § 5 LMZDV und die Unterschrift.")
        }
        #endif
    }

    // MARK: Laden

    private func laden() {
        let brain = TheBrain.shared
        betrieb = brain.get("^BETRIEB.NAME") ?? ""
        anschrift = brain.get("^BETRIEB.ANSCHRIFT") ?? ""
        let e = AllergenAufrollBruecke.rolleAuf(rezeptID: rezeptID, schreiben: false)
        ergebnis = e
        unterschrift = e.flatMap {
            AllergenAufrollBruecke.unterschrift(rezeptID: rezeptID, zu: $0)
        }
    }

    private func heute() -> String {
        let f = DateFormatter()
        f.dateFormat = "dd.MM.yyyy"
        return f.string(from: Date())
    }

    private func lesbaresDatum(_ iso: String) -> String {
        guard let d = ISO8601DateFormatter().date(from: iso) else { return iso }
        let f = DateFormatter()
        f.dateFormat = "dd.MM.yyyy"
        return f.string(from: d)
    }
}
