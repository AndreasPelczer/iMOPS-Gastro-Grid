//
//  EtikettLeser.swift
//  iMOPS-Gastro-Grid
//
//  Liest ein Zutatenverzeichnis und schlaegt Allergene vor (28.11.2026).
//
//  WARUM DAS OHNE KI GEHT:
//  Art. 21 Abs. 1 b LMIV verlangt, dass die Bezeichnung des Allergens im
//  Zutatenverzeichnis "durch einen Schriftsatz hervorgehoben" wird, "durch den
//  sie sich von dem Rest des Zutatenverzeichnisses eindeutig abhebt". In der
//  Praxis sind das GROSSBUCHSTABEN oder Fettdruck. Das Etikett markiert die
//  Antwort also selbst — man muss sie nur lesen, nicht raten.
//
//  Reines OCR erkennt Fettdruck nicht zuverlaessig, Grossschreibung schon.
//  Deshalb zwei Netze: die hervorgehobenen Woerter, und zusaetzlich der ganze
//  Text gegen die Begriffstabelle. Was dabei unsicher bleibt, wird zur Frage.
//
//  NICHTS HIER IST EINE DEKLARATION. Jeder Fund ist ein Vorschlag, den ein
//  Mensch bestaetigt — wie beim AllergenAufroller: Vorschlag ist kein Treffer.
//
//  Kein Vision, kein SwiftUI: der Kern ist ausserhalb von Xcode pruefbar.
//

import Foundation

// MARK: - Die Tabelle

struct AllergenBegriff: Decodable, Equatable {
    let wort: String
    let code: String
    /// Darf dieser Begriff auch INNERHALB eines zusammengesetzten Wortes treffen?
    /// Nur fuer Getreidenamen gesetzt (Weizenmehl, Hartweizengriess).
    let teilwort: Bool
}

/// "Dieses Wort darf diese Codes NICHT ausloesen." Leere Liste = gar keine.
struct Ausnahme: Decodable, Equatable {
    let wort: String
    let codes: [String]
}

struct AllergenTabelle: Decodable {
    let stand: String
    let quelle: String
    let hinweis: String
    /// Woerter, die einen Begriff ENTHALTEN, aber keiner sind — CODE-BEZOGEN.
    /// Buchweizen ist glutenfrei (nicht A), gibt aber sonst nichts her.
    /// Sojamilch ist KEIN G, aber sehr wohl F. Eine pauschale Ausnahme waere
    /// hier falsch und wuerde ein echtes Allergen verschlucken.
    let nicht: [Ausnahme]
    let begriffe: [AllergenBegriff]

    static func laden(bundle: Bundle = .main, name: String = "Allergen_Begriffe") -> AllergenTabelle? {
        guard let url = bundle.url(forResource: name, withExtension: "json"),
              let daten = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(AllergenTabelle.self, from: daten)
    }
}

// MARK: - Befunde

enum Fundweg: String, Equatable {
    /// Das Wort stand in Grossbuchstaben — so wie Art. 21 LMIV es verlangt.
    case hervorgehoben = "hervorgehoben"
    /// Nur im laufenden Text gefunden. Schwaecher: koennte auch Beiwerk sein.
    case imText = "im Text"
}

struct EtikettFund: Equatable {
    let gefunden: String      // das Wort, wie es auf dem Etikett stand
    let begriff: String       // der Tabellenbegriff, der getroffen hat
    let code: String          // A–N
    let weg: Fundweg
}

struct EtikettBefund: Equatable {
    let codes: [String]
    let funde: [EtikettFund]
    /// Hervorgehobene Woerter, zu denen die Tabelle nichts weiss.
    /// Das koennen Allergene sein, die wir nicht kennen — oder eine Marke.
    /// Sie werden gezeigt, nicht verschluckt.
    let offeneHervorhebungen: [String]
    /// Ist die Hervorhebung ueberhaupt aussagekraeftig? Manche Etiketten sind
    /// KOMPLETT in Grossbuchstaben gesetzt; dann traegt das Signal nichts.
    let hervorhebungBrauchbar: Bool

    var satz: String {
        if codes.isEmpty && offeneHervorhebungen.isEmpty {
            return "Nichts gefunden. Das heisst NICHT allergenfrei — es heisst, "
                 + "dass der Text nichts hergab. Bitte selbst lesen."
        }
        var teile: [String] = []
        if !codes.isEmpty { teile.append("Vorschlag: \(codes.joined(separator: ", "))") }
        if !hervorhebungBrauchbar {
            teile.append("Achtung: das Etikett ist durchgehend gross gesetzt, "
                       + "die Hervorhebung nach Art. 21 LMIV ist hier kein Hinweis")
        }
        if !offeneHervorhebungen.isEmpty {
            teile.append("\(offeneHervorhebungen.count) hervorgehobene(s) Wort(e) ohne Zuordnung: "
                       + offeneHervorhebungen.joined(separator: ", "))
        }
        return teile.joined(separator: " · ") + ". Jeder Fund muss bestaetigt werden."
    }
}

// MARK: - Der Leser

enum EtikettLeser {

    /// Ab diesem Anteil grossgeschriebener Woerter ist die Hervorhebung wertlos.
    static let grossSchwelle = 0.6

    static func normal(_ s: String) -> String {
        let gefaltet = s.folding(options: [.caseInsensitive, .widthInsensitive],
                                 locale: Locale(identifier: "de_DE")).lowercased()
        return String(gefaltet.map { $0.isLetter || $0.isNumber ? $0 : " " })
            .split(separator: " ", omittingEmptySubsequences: true)
            .joined(separator: " ")
    }

    /// Steht das Wort komplett in Grossbuchstaben? (mindestens 3 Buchstaben)
    static func istHervorgehoben(_ wort: String) -> Bool {
        let buchstaben = wort.filter { $0.isLetter }
        guard buchstaben.count >= 3 else { return false }
        return buchstaben.allSatisfy { $0.isUppercase }
    }

    static func lies(_ text: String, tabelle: AllergenTabelle) -> EtikettBefund {
        // Woerter mit Originalschreibung behalten
        let roh = text.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" })
            .map(String.init).filter { !$0.isEmpty }
        guard !roh.isEmpty else {
            return EtikettBefund(codes: [], funde: [], offeneHervorhebungen: [],
                                 hervorhebungBrauchbar: false)
        }

        let grossAnteil = Double(roh.filter(istHervorgehoben).count) / Double(roh.count)
        let brauchbar = grossAnteil > 0 && grossAnteil < grossSchwelle

        // Ausnahmen werden als ENTHALTEN geprueft, nicht als Gleichheit:
        // auf dem Etikett steht "Buchweizenmehl", in der Tabelle "buchweizen".
        let ausnahmen = tabelle.nicht.map { (wort: normal($0.wort), codes: Set($0.codes)) }
        func verboten(_ wort: String, _ code: String) -> Bool {
            for a in ausnahmen where wort.contains(a.wort) {
                if a.codes.isEmpty || a.codes.contains(code) { return true }
            }
            return false
        }
        // laengste Begriffe zuerst: "haselnuss" vor kuerzeren Treffern
        let begriffe = tabelle.begriffe.sorted { $0.wort.count > $1.wort.count }

        var funde: [EtikettFund] = []
        var codes = Set<String>()
        var offen: [String] = []
        var schonGesehen = Set<String>()

        // Einzelwoerter und Zweiwortgruppen pruefen ("creme fraiche")
        var kandidaten: [(text: String, gross: Bool)] = roh.map { ($0, istHervorgehoben($0)) }
        for i in 0..<max(0, roh.count - 1) {
            kandidaten.append((roh[i] + " " + roh[i+1],
                               istHervorgehoben(roh[i]) && istHervorgehoben(roh[i+1])))
        }

        // Einzelwoerter zuerst; eine Zweiwortgruppe wird nur geprueft, wenn
        // keines ihrer Woerter allein schon getroffen hat (sonst doppelte Funde).
        var einzelTreffer = Set<String>()

        for (wort, gross) in kandidaten {
            let n = normal(wort)
            guard !n.isEmpty else { continue }
            let istPaar = wort.contains(" ")
            if istPaar {
                let teile = wort.split(separator: " ").map { normal(String($0)) }
                if teile.contains(where: { einzelTreffer.contains($0) }) { continue }
            }

            var treffer: AllergenBegriff?
            for b in begriffe {
                let bn = normal(b.wort)
                if n == bn, !verboten(n, b.code) { treffer = b; break }
                if b.teilwort, n.contains(bn), !verboten(n, b.code) { treffer = b; break }
            }

            if let b = treffer {
                if !istPaar { einzelTreffer.insert(n) }
                let schluessel = n + "|" + b.code
                if schonGesehen.insert(schluessel).inserted {
                    funde.append(EtikettFund(
                        gefunden: wort, begriff: b.wort, code: b.code,
                        weg: (gross && brauchbar) ? .hervorgehoben : .imText))
                    codes.insert(b.code)
                }
            } else if gross && brauchbar && !wort.contains(" ") && wort.count >= 4 {
                if !offen.contains(wort) { offen.append(wort) }
            }
        }

        return EtikettBefund(
            codes: codes.sorted(),
            funde: funde.sorted { ($0.code, $0.gefunden) < ($1.code, $1.gefunden) },
            offeneHervorhebungen: offen,
            hervorhebungBrauchbar: brauchbar
        )
    }
}
