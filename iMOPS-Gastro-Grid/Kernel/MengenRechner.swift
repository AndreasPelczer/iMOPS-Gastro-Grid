//
//  MengenRechner.swift
//  iMOPS-Gastro-Grid
//
//  Rezeptmengen auf eine andere Portionszahl hochrechnen (29.11.2026).
//
//  Die Regel dieser Datei ist dieselbe wie beim Gedankenstrich auf dem
//  Aushang: eine Zahl, die aussieht wie gerechnet, muss gerechnet sein.
//
//  Darum wird hier NICHTS geschaetzt. "etwas Muskat" bleibt "etwas Muskat"
//  und wird sichtbar als nicht gerechnet gemeldet. Wer aus "etwas" fuer
//  120 Portionen "30 etwas" macht, schreibt eine Zahl auf den Zettel, die
//  niemand verantwortet — und auf dem Zettel sieht sie echt aus.
//
//  Einheiten: g, kg, ml, l, Stueck, Bund. Kiste, Karton und Sack sind
//  EINKAUFSeinheiten, keine Rezepteinheiten — im Rezept steht kg, beim
//  Bestellen wird daraus ein Sack. Das ist ein anderes Thema (Packungs-
//  groesse am Produkt) und hat hier absichtlich nichts zu suchen.
//
//  Reiner Kern: kein SwiftUI, kein TheBrain, keine Seiteneffekte.
//

import Foundation

// MARK: - Einheiten

/// Die Einheiten, in denen eine Rezeptur rechenbar ist.
enum Mengeneinheit: String, Equatable, CaseIterable {
    case gramm, kilogramm, milliliter, liter, stueck, bund

    /// Wie die Einheit auf dem Zettel steht.
    var kurz: String {
        switch self {
        case .gramm:      return "g"
        case .kilogramm:  return "kg"
        case .milliliter: return "ml"
        case .liter:      return "l"
        case .stueck:     return "Stück"
        case .bund:       return "Bund"
        }
    }

    /// Masse und Volumen darf man hoch- und runterstufen, Stueck und Bund nicht.
    var istTeilbar: Bool {
        switch self {
        case .stueck, .bund: return false
        default:             return true
        }
    }

    /// Schreibweisen aus der Kueche. Links steht, was getippt wird.
    static func erkenne(_ rohtext: String) -> Mengeneinheit? {
        let s = Mengenschreibweise.schlicht(rohtext)
        guard !s.isEmpty else { return nil }
        switch s {
        case "g", "gr", "gramm":                                  return .gramm
        case "kg", "kilo", "kilos", "kilogramm":                  return .kilogramm
        case "ml", "milliliter":                                  return .milliliter
        case "l", "ltr", "liter":                                 return .liter
        case "stk", "stck", "st", "stuck", "stueck", "stuecke",
             "stucke", "stueck.", "pc", "pcs":                    return .stueck
        case "bund", "bd", "bdl", "bunde":                        return .bund
        default:                                                  return nil
        }
    }
}

// MARK: - Schreibweisen

/// Kleine Helfer, damit "Stück", "STK." und "stueck" dasselbe sind.
enum Mengenschreibweise {

    /// Kleinschreibung, Umlaute aufgeloest, Punkt am Ende weg.
    static func schlicht(_ text: String) -> String {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        s = s.replacingOccurrences(of: "ä", with: "a")
        s = s.replacingOccurrences(of: "ö", with: "o")
        s = s.replacingOccurrences(of: "ü", with: "u")
        s = s.replacingOccurrences(of: "ß", with: "ss")
        while s.hasSuffix(".") { s.removeLast() }
        return s.trimmingCharacters(in: .whitespaces)
    }

    /// Bruchzeichen, wie sie in Kochbuechern stehen.
    static let bruchzeichen: [Character: Double] = [
        "½": 0.5, "⅓": 1.0 / 3.0, "⅔": 2.0 / 3.0,
        "¼": 0.25, "¾": 0.75, "⅛": 0.125
    ]

    /// Woerter, die ausdruecklich KEINE Menge sind. Sie sind kein Fehler —
    /// sie sind eine Angabe, die ein Mensch beim Kochen trifft.
    static let keineMenge: Set<String> = [
        "etwas", "wenig", "nach geschmack", "nach bedarf", "n.b", "nb",
        "prise", "eine prise", "1 prise", "messerspitze", "spritzer",
        "nach belieben", "reichlich", "zum abschmecken", "abschmecken",
        "nach wunsch", "ausreichend", "beliebig"
    ]
}

// MARK: - Ein gelesener Wert

struct Mengenwert: Equatable {
    let zahl: Double
    let einheit: Mengeneinheit
    /// "ca." bleibt stehen, wenn es dagestanden hat — eine Ungefaehr-Angabe
    /// wird durch Multiplizieren nicht genauer.
    let praefix: String

    init(zahl: Double, einheit: Mengeneinheit, praefix: String = "") {
        self.zahl = zahl
        self.einheit = einheit
        self.praefix = praefix
    }
}

/// Was beim Lesen einer Mengenangabe herauskommt.
enum Mengenbefund: Equatable {
    case rechenbar(Mengenwert)
    case nichtRechenbar(grund: String)

    var wert: Mengenwert? {
        if case .rechenbar(let w) = self { return w }
        return nil
    }
}

// MARK: - Der Leser

enum MengenLeser {

    /// Liest Mengenfeld und Einheitenfeld einer Zutatenzeile.
    ///
    /// Beide Felder sind in TheBrain Freitext — die Kueche tippt "100"/"g",
    /// aber auch "1 1/2"/"kg", "100 g"/"" oder "etwas"/"".
    static func lies(menge: String, einheit: String) -> Mengenbefund {
        let roh = menge.trimmingCharacters(in: .whitespacesAndNewlines)

        // Leer ist nicht null. Leer ist eine Luecke.
        if roh.isEmpty {
            return .nichtRechenbar(grund: "ohne Mengenangabe")
        }

        let schlicht = Mengenschreibweise.schlicht(roh)
        if Mengenschreibweise.keineMenge.contains(schlicht) {
            return .nichtRechenbar(grund: "„\(roh)“ ist keine Menge, das entscheidet der Koch")
        }

        // Bereiche ("2-3 Zwiebeln") kann man strecken, aber dann steht auf dem
        // Zettel eine Spanne, die keiner festgelegt hat. Lieber nachfragen.
        if istBereich(schlicht) {
            return .nichtRechenbar(grund: "Spanne „\(roh)“ — bitte eine Menge festlegen")
        }

        var rest = roh
        var praefix = ""
        for wort in ["ca.", "ca", "etwa", "ungefähr", "ungefaehr", "ungef."] {
            if Mengenschreibweise.schlicht(rest).hasPrefix(Mengenschreibweise.schlicht(wort)),
               rest.count > wort.count {
                let kopf = String(rest.prefix(wort.count))
                if Mengenschreibweise.schlicht(kopf) == Mengenschreibweise.schlicht(wort) {
                    rest = String(rest.dropFirst(wort.count))
                        .trimmingCharacters(in: .whitespaces)
                    praefix = "ca."
                    break
                }
            }
        }

        // Zahl und Resttext trennen.
        guard let (zahl, resttext) = zahlVorne(rest) else {
            return .nichtRechenbar(grund: "„\(roh)“ ist keine Zahl")
        }
        guard zahl > 0 else {
            return .nichtRechenbar(grund: "Menge 0 — nichts zum Hochrechnen")
        }

        // Einheit: aus dem Einheitenfeld, sonst aus dem Resttext des Mengenfelds.
        let ausFeld = Mengeneinheit.erkenne(einheit)
        let ausText = resttext.isEmpty ? nil : Mengeneinheit.erkenne(resttext)

        if !resttext.isEmpty && ausText == nil {
            return .nichtRechenbar(grund: "„\(resttext)“ ist keine Einheit, die ich umrechnen kann")
        }

        switch (ausFeld, ausText) {
        case (nil, nil):
            let was = einheit.trimmingCharacters(in: .whitespaces)
            return .nichtRechenbar(grund: was.isEmpty
                ? "ohne Einheit — g, kg, ml, l, Stück oder Bund"
                : "Einheit „\(was)“ kann ich nicht umrechnen")
        case (let f?, nil):
            return .rechenbar(Mengenwert(zahl: zahl, einheit: f, praefix: praefix))
        case (nil, let t?):
            return .rechenbar(Mengenwert(zahl: zahl, einheit: t, praefix: praefix))
        case (let f?, let t?):
            guard f == t else {
                return .nichtRechenbar(
                    grund: "Einheit steht zweimal und verschieden: „\(resttext)“ und „\(einheit)“")
            }
            return .rechenbar(Mengenwert(zahl: zahl, einheit: f, praefix: praefix))
        }
    }

    private static func istBereich(_ s: String) -> Bool {
        for trenner in ["-", "–", " bis "] where s.contains(trenner) {
            let teile = s.components(separatedBy: trenner)
            if teile.count == 2,
               teile.allSatisfy({ zahlVorne($0.trimmingCharacters(in: .whitespaces)) != nil }) {
                return true
            }
        }
        return false
    }

    /// Liest eine Zahl am Anfang und gibt den Rest zurueck.
    /// Kann "100", "0,5", "1/2", "1 1/2", "1½" und "100g".
    static func zahlVorne(_ text: String) -> (Double, String)? {
        var summe: Double?
        var reststuecke: [String] = []
        let stuecke = text.split(separator: " ", omittingEmptySubsequences: true).map(String.init)

        for (i, stueck) in stuecke.enumerated() {
            if !reststuecke.isEmpty {
                reststuecke.append(stueck)
                continue
            }
            let (zahl, anhang) = zerlege(stueck)
            guard let z = zahl else {
                // Das erste Stueck MUSS eine Zahl sein.
                if i == 0 { return nil }
                reststuecke.append(stueck)
                continue
            }
            summe = (summe ?? 0) + z
            if !anhang.isEmpty {
                reststuecke.append(anhang)
            }
        }

        guard let ergebnis = summe else { return nil }
        return (ergebnis, reststuecke.joined(separator: " ").trimmingCharacters(in: .whitespaces))
    }

    /// Zerlegt ein Stueck in Zahl und Anhang: "100g" -> (100, "g"), "1/2" -> (0.5, "").
    private static func zerlege(_ stueck: String) -> (Double?, String) {
        guard !stueck.isEmpty else { return (nil, "") }

        // Bruchzeichen am Ende: "1½"
        if let letztes = stueck.last, let bruch = Mengenschreibweise.bruchzeichen[letztes] {
            let kopf = String(stueck.dropLast())
            if kopf.isEmpty { return (bruch, "") }
            if let (z, rest) = zahlUndRest(kopf), rest.isEmpty { return (z + bruch, "") }
            return (nil, stueck)
        }
        // Bruchzeichen allein
        if stueck.count == 1, let bruch = Mengenschreibweise.bruchzeichen[stueck.first!] {
            return (bruch, "")
        }
        guard let (zahl, rest) = zahlUndRest(stueck) else { return (nil, stueck) }
        return (zahl, rest)
    }

    /// Trennt die fuehrenden Zahlzeichen vom Rest und rechnet Brueche aus.
    private static func zahlUndRest(_ stueck: String) -> (Double, String)? {
        let zahlzeichen = Set("0123456789,./")
        var kopf = ""
        var rest = ""
        for z in stueck {
            if rest.isEmpty && zahlzeichen.contains(z) { kopf.append(z) } else { rest.append(z) }
        }
        guard !kopf.isEmpty else { return nil }

        if kopf.contains("/") {
            let teile = kopf.components(separatedBy: "/")
            guard teile.count == 2,
                  let oben = Double(teile[0].replacingOccurrences(of: ",", with: ".")),
                  let unten = Double(teile[1].replacingOccurrences(of: ",", with: ".")),
                  unten != 0 else { return nil }
            return (oben / unten, rest)
        }
        guard let z = Double(kopf.replacingOccurrences(of: ",", with: ".")) else { return nil }
        return (z, rest)
    }
}

// MARK: - Lesbar machen

enum MengenSchrift {

    /// Schreibt einen Wert so, wie er auf dem Zettel lesbar ist:
    /// 18750 g werden 18,75 kg, 0,25 kg werden 250 g.
    static func lesbar(_ wert: Mengenwert) -> String {
        var zahl = wert.zahl
        var einheit = wert.einheit

        if einheit.istTeilbar {
            switch einheit {
            // Die Schwelle liegt bei 999,5 und nicht bei 1000, weil sonst
            // 999,9 g als "1000 g" dastehen wuerde statt als "1 kg".
            case .gramm where zahl >= 999.5:
                zahl /= 1000; einheit = .kilogramm
            case .kilogramm where zahl < 0.9995:
                zahl *= 1000; einheit = .gramm
            case .milliliter where zahl >= 999.5:
                zahl /= 1000; einheit = .liter
            case .liter where zahl < 0.9995:
                zahl *= 1000; einheit = .milliliter
            default:
                break
            }
        }

        let stellen: Int
        switch einheit {
        case .gramm, .milliliter:        stellen = zahl >= 10 ? 0 : 1
        case .kilogramm, .liter:         stellen = 3
        case .stueck, .bund:             stellen = 2
        }

        let kopf = wert.praefix.isEmpty ? "" : wert.praefix + " "
        return "\(kopf)\(zahlText(zahl, stellen: stellen)) \(einheit.kurz)"
    }

    /// Deutsche Schreibweise, ohne Nullen am Ende.
    static func zahlText(_ zahl: Double, stellen: Int) -> String {
        var s = String(format: "%.\(stellen)f", zahl)
        if s.contains(".") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s.replacingOccurrences(of: ".", with: ",")
    }
}

// MARK: - Der Faktor

enum FaktorBefund: Equatable {
    case faktor(Double)
    case fehlt(grund: String)

    var wert: Double? {
        if case .faktor(let f) = self { return f }
        return nil
    }
}

// MARK: - Hochgerechnete Zeile

struct HochgerechneteZeile: Equatable, Identifiable {
    let index: String
    let name: String
    let altMenge: String
    let altEinheit: String
    /// Die neue Menge — nil heisst: nicht gerechnet, und das wird auch so gezeigt.
    let neueMenge: String?
    /// Warum nicht gerechnet wurde. Nur gesetzt, wenn neueMenge nil ist.
    let hinweis: String?

    var id: String { index }
    var istGerechnet: Bool { neueMenge != nil }

    /// Wie die alte Zeile dasteht, fuer den Vergleich daneben.
    var altText: String {
        let m = altMenge.trimmingCharacters(in: .whitespaces)
        let e = altEinheit.trimmingCharacters(in: .whitespaces)
        if m.isEmpty && e.isEmpty { return "—" }
        return "\(m) \(e)".trimmingCharacters(in: .whitespaces)
    }
}

/// Das Ergebnis einer Hochrechnung — mit der Zahl, die es verrechenbar macht:
/// wie viele Zeilen NICHT gerechnet wurden.
struct Hochrechnung: Equatable {
    let faktor: Double
    let grundPortionen: Double
    let zielPortionen: Double
    let zeilen: [HochgerechneteZeile]

    var anzahlGerechnet: Int { zeilen.filter(\.istGerechnet).count }
    var anzahlOffen: Int { zeilen.count - anzahlGerechnet }
    var istLueckenlos: Bool { anzahlOffen == 0 && !zeilen.isEmpty }

    /// Der Satz, der unter der Liste steht. Er nennt die Luecke immer zuerst.
    var befundSatz: String {
        if zeilen.isEmpty { return "Diese Rezeptur hat keine Zutatenzeilen." }
        if istLueckenlos {
            return "Alle \(zeilen.count) Zeilen hochgerechnet."
        }
        return "\(anzahlOffen) von \(zeilen.count) Zeilen musst du selbst festlegen — "
             + "sie sind unten als „nicht gerechnet“ markiert."
    }

    var faktorText: String {
        "× " + MengenSchrift.zahlText(faktor, stellen: 3)
    }
}

// MARK: - Der Rechner

enum MengenRechner {

    /// Eine Zutatenzeile, wie der Rechner sie braucht. Entkoppelt vom Kernel,
    /// damit der Rechner ohne TheBrain testbar bleibt.
    struct Zeile: Equatable {
        let index: String
        let name: String
        let menge: String
        let einheit: String

        init(index: String, name: String, menge: String = "", einheit: String = "") {
            self.index = index
            self.name = name
            self.menge = menge
            self.einheit = einheit
        }
    }

    /// Faktor aus "Rezeptur ergibt" und "ich brauche".
    static func faktor(grundPortionen: String, zielPortionen: String) -> FaktorBefund {
        guard let grund = portionszahl(grundPortionen), grund > 0 else {
            return .fehlt(grund: "Die Rezeptur sagt nicht, für wie viele Portionen sie gilt.")
        }
        guard let ziel = portionszahl(zielPortionen), ziel > 0 else {
            return .fehlt(grund: "Für wie viele Portionen brauchst du sie?")
        }
        return .faktor(ziel / grund)
    }

    static func portionszahl(_ text: String) -> Double? {
        let roh = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !roh.isEmpty else { return nil }
        guard let (zahl, _) = MengenLeser.zahlVorne(roh), zahl > 0 else { return nil }
        return zahl
    }

    /// Rechnet die Zeilen hoch. Was nicht lesbar ist, bleibt stehen und wird gemeldet.
    static func rechne(zeilen: [Zeile], grundPortionen: String,
                       zielPortionen: String) -> Hochrechnung? {
        guard case .faktor(let f) = faktor(grundPortionen: grundPortionen,
                                           zielPortionen: zielPortionen),
              let grund = portionszahl(grundPortionen),
              let ziel = portionszahl(zielPortionen) else { return nil }

        let gerechnet = zeilen.map { zeile -> HochgerechneteZeile in
            switch MengenLeser.lies(menge: zeile.menge, einheit: zeile.einheit) {
            case .rechenbar(let w):
                let neu = Mengenwert(zahl: w.zahl * f, einheit: w.einheit, praefix: w.praefix)
                return HochgerechneteZeile(
                    index: zeile.index, name: zeile.name,
                    altMenge: zeile.menge, altEinheit: zeile.einheit,
                    neueMenge: MengenSchrift.lesbar(neu), hinweis: nil)
            case .nichtRechenbar(let grund):
                return HochgerechneteZeile(
                    index: zeile.index, name: zeile.name,
                    altMenge: zeile.menge, altEinheit: zeile.einheit,
                    neueMenge: nil, hinweis: grund)
            }
        }

        return Hochrechnung(faktor: f, grundPortionen: grund,
                            zielPortionen: ziel, zeilen: gerechnet)
    }
}
