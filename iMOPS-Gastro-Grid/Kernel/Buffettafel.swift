//
//  Buffettafel.swift
//  iMOPS-Gastro-Grid
//
//  Stufe 0 des Buffet-Segments (29.11.2026): der Bildschirm am Buffet.
//
//  Die Matrix (AushangMatrix) ist fuer Papier gebaut — 14 Spalten, A4 quer.
//  Auf einem Schirm im Gastraum liest das niemand. Darum dreht die Tafel es
//  um: je Gericht stehen NUR die Allergene da, die es wirklich enthaelt,
//  im Wortlaut des Anhangs II. Kein Raster, keine Striche.
//
//  Das ist kein neuer Befund, sondern dieselbe Quelle anders geschrieben:
//  gebaut wird ausschliesslich aus einer fertigen `AushangMatrix`. Was dort
//  "in Pruefung" heisst, behauptet auch hier nichts.
//
//  Drei Dinge, die hier mit Absicht so sind:
//  — Ohne Betrieb, Anschrift und Freigeber entsteht keine Tafel. Eine Luecke
//    sperrt den Aushang, und ein Bildschirm ist ein Aushang.
//  — `standISO` steht mit in den Daten, damit der Schirm SELBST merken kann,
//    dass er eine alte Tafel zeigt. E-Paper und Bildschirme zeigen ihr letztes
//    Bild weiter, auch wenn niemand mehr Daten schickt — ein schoenes falsches
//    Schild ist schlimmer als ein schwarzes.
//  — Der Grund, warum ein Gericht in Pruefung ist, geht NICHT an den Gast.
//    "UNVOLLSTAENDIG - 3 Zutaten ohne Stammsatz" ist ein Satz fuer die Kueche.
//    Der Gast bekommt den Satz, der ihm hilft: frag das Kuechenteam.
//
//  Rein: kein SwiftUI, kein TheBrain, kein Netz.
//

import Foundation

// MARK: - Was auf der Tafel steht

struct TafelAllergen: Codable, Equatable {
    let code: String
    let text: String
}

struct TafelZusatz: Codable, Equatable {
    let nummer: Int
    let klartext: String
}

struct TafelGericht: Codable, Equatable {
    let nummer: String
    let name: String
    let inPruefung: Bool
    /// Nur gesetzt, wenn `inPruefung`. Fuer den Gast formuliert, nicht fuer die Kueche.
    let hinweis: String?
    /// Leer, wenn das Gericht keines der 14 enthaelt — das ist eine Aussage.
    let allergene: [TafelAllergen]
    /// "A: Weizen" — Anhang II verlangt die Art, sie passt in kein Kuerzel.
    let arten: [String]
    let zusatz: [TafelZusatz]
}

struct Buffettafel: Codable, Equatable {
    let version: Int
    let betrieb: String
    let anschrift: String
    /// Lesbar fuer den Gast: "29.11.2026, 18:30 Uhr".
    let stand: String
    /// Maschinenlesbar, damit der Schirm selbst merkt, dass er veraltet ist.
    let standISO: String
    let freigabeVon: String
    let gerichte: [TafelGericht]
    let legendeAllergene: [TafelAllergen]
    let legendeZusatz: [TafelZusatz]
    let anzahlInPruefung: Int
    let fusshinweis: String
}

enum TafelErgebnis: Equatable {
    case tafel(Buffettafel)
    case gesperrt(grund: String)

    var tafelOderNil: Buffettafel? {
        if case .tafel(let t) = self { return t }
        return nil
    }
}

// MARK: - Der Bauer

enum BuffettafelBauer {

    /// Steigt, wenn sich das Format aendert. Der Schirm prueft sie.
    static let version = 1

    /// Was der Gast liest, wenn zu einem Gericht noch nichts freigegeben ist.
    static let pruefSatz = "Zu diesem Gericht liegt noch keine freigegebene Angabe vor. "
                         + "Bitte frag das Küchenteam."

    static func baue(matrix: AushangMatrix, freigabeVon: String,
                     jetzt: Date = Date()) -> TafelErgebnis {

        let betrieb = matrix.betrieb.trimmingCharacters(in: .whitespacesAndNewlines)
        let anschrift = matrix.anschrift.trimmingCharacters(in: .whitespacesAndNewlines)
        let wer = freigabeVon.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !betrieb.isEmpty else {
            return .gesperrt(grund: "Ohne Betriebsnamen keine Tafel (Art. 8 LMIV: "
                                  + "es muss erkennbar sein, wer verantwortlich ist).")
        }
        guard !anschrift.isEmpty else {
            return .gesperrt(grund: "Ohne Anschrift keine Tafel (Art. 8 LMIV).")
        }
        guard !wer.isEmpty else {
            return .gesperrt(grund: "Ohne Freigeber keine Tafel — jemand muss "
                                  + "geprüft haben, was am Buffet hängt.")
        }
        guard !matrix.zeilen.isEmpty else {
            return .gesperrt(grund: "Kein Gericht ausgewählt.")
        }

        // Nachschlagewerke aus der Matrix. Nie von Hand getippt.
        var allergenText: [String: String] = [:]
        for a in matrix.legendeAllergene { allergenText[a.code] = a.text }
        var zusatzText: [Int: String] = [:]
        for z in matrix.legendeZusatz { zusatzText[z.nummer] = z.klartext }

        let gerichte = matrix.zeilen.map { zeile -> TafelGericht in
            guard !zeile.inPruefung else {
                // Nichts behaupten. Auch keine leere Allergenliste, die wie
                // "enthaelt keines" aussieht — darum der Hinweis daneben.
                return TafelGericht(nummer: zeile.nummer, name: zeile.gericht,
                                    inPruefung: true, hinweis: pruefSatz,
                                    allergene: [], arten: [], zusatz: [])
            }
            return TafelGericht(
                nummer: zeile.nummer,
                name: zeile.gericht,
                inPruefung: false,
                hinweis: nil,
                allergene: zeile.codes.map {
                    TafelAllergen(code: $0, text: allergenText[$0] ?? $0)
                },
                arten: zeile.artFussnoten,
                zusatz: zeile.zusatzNummern.map {
                    TafelZusatz(nummer: $0, klartext: zusatzText[$0] ?? "")
                })
        }

        return .tafel(Buffettafel(
            version: version,
            betrieb: betrieb,
            anschrift: anschrift,
            stand: lesbarerStand(jetzt),
            standISO: isoStand(jetzt),
            freigabeVon: wer,
            gerichte: gerichte,
            legendeAllergene: matrix.legendeAllergene.map {
                TafelAllergen(code: $0.code, text: $0.text)
            },
            legendeZusatz: matrix.legendeZusatz.map {
                TafelZusatz(nummer: $0.nummer, klartext: $0.klartext)
            },
            anzahlInPruefung: matrix.anzahlInPruefung,
            fusshinweis: AushangMatrixBauer.fusshinweis))
    }

    // MARK: Daten fuer den Schirm

    /// Die Tafel als JSON, so wie der Bildschirm sie liest.
    static func json(_ tafel: Buffettafel) -> Data? {
        let kodierer = JSONEncoder()
        kodierer.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? kodierer.encode(tafel)
    }

    // MARK: Zeit

    static func lesbarerStand(_ datum: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "dd.MM.yyyy, HH:mm"
        return f.string(from: datum) + " Uhr"
    }

    static func isoStand(_ datum: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.string(from: datum)
    }
}
