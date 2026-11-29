//
//  AushangBlatt.swift
//  iMOPS-Gastro-Grid
//
//  Das Blatt, das in der Kueche haengt und dem Pruefer hingelegt wird (29.11.2026).
//
//  Rechtlich ist es die Aufzeichnung nach § 4 Abs. 4 Nr. 2 LMIDV ueber die
//  verwendeten Zutaten — die Grundlage, auf der muendliche Auskunft ueberhaupt
//  erlaubt ist. Deshalb gilt hier haerter als sonst: ein unvollstaendiges Blatt
//  ist nicht "fast fertig", es ist wertlos und darf nicht entstehen.
//
//  Diese Datei ist rein: kein SwiftUI, kein TheBrain, keine Datei, kein PDF.
//  Sie entscheidet nur, OB ein Blatt entsteht und WAS daraufsteht.
//  Grundlage: docs AUSHANG-VORLAGE (Vault 50-Business/Gastro-Winterhalter).
//

import Foundation

// MARK: - Anhang II LMIV: der volle Wortlaut

/// Die App zeigt "Gluten". Das Gesetz will "Glutenhaltiges Getreide und daraus
/// hergestellte Erzeugnisse" — und bei Getreide und Schalenfruechten zusaetzlich
/// die konkrete Art. Das UI-Kuerzel ist kein Aushang-Text.
enum AnhangII {

    struct Wortlaut: Equatable {
        let code: String
        let text: String
        /// Anhang II verlangt hier die konkrete Art (Weizen? Mandel?).
        let artNoetig: Bool
    }

    static let wortlaute: [String: Wortlaut] = [
        "A": .init(code: "A", text: "Glutenhaltiges Getreide und daraus hergestellte Erzeugnisse", artNoetig: true),
        "B": .init(code: "B", text: "Krebstiere und daraus gewonnene Erzeugnisse", artNoetig: false),
        "C": .init(code: "C", text: "Eier und daraus gewonnene Erzeugnisse", artNoetig: false),
        "D": .init(code: "D", text: "Fische und daraus gewonnene Erzeugnisse", artNoetig: false),
        "E": .init(code: "E", text: "Erdnüsse und daraus gewonnene Erzeugnisse", artNoetig: false),
        "F": .init(code: "F", text: "Sojabohnen und daraus gewonnene Erzeugnisse", artNoetig: false),
        "G": .init(code: "G", text: "Milch und daraus gewonnene Erzeugnisse (einschließlich Laktose)", artNoetig: false),
        "H": .init(code: "H", text: "Schalenfrüchte und daraus gewonnene Erzeugnisse", artNoetig: true),
        "I": .init(code: "I", text: "Sellerie und daraus gewonnene Erzeugnisse", artNoetig: false),
        "J": .init(code: "J", text: "Senf und daraus gewonnene Erzeugnisse", artNoetig: false),
        "K": .init(code: "K", text: "Sesamsamen und daraus gewonnene Erzeugnisse", artNoetig: false),
        "L": .init(code: "L", text: "Schwefeldioxid und Sulfite (über 10 mg/kg bzw. 10 mg/l als SO₂)", artNoetig: false),
        "M": .init(code: "M", text: "Lupinen und daraus gewonnene Erzeugnisse", artNoetig: false),
        "N": .init(code: "N", text: "Weichtiere und daraus gewonnene Erzeugnisse", artNoetig: false),
    ]
}

// MARK: - Die konkrete Art aus dem Zutatennamen

/// Anhang II zaehlt die Getreide und die Schalenfruechte einzeln auf. "Enthaelt A"
/// genuegt nicht — es muss Weizen oder Roggen dastehen. Die Art steht heute
/// nirgends als Feld, aber sehr oft im Zutatennamen ("Weizenmehl", "Haselnuesse").
/// Diese Erkennung liest sie dort heraus. Findet sie nichts, wird NICHT
/// verallgemeinert — dann ist das eine Luecke und das Blatt wird gesperrt.
enum ArtErkennung {

    /// Anhang II Nr. 1: glutenhaltige Getreide.
    static let getreide: [(wort: String, art: String)] = [
        ("weizen", "Weizen"), ("hartweizen", "Weizen"), ("weichweizen", "Weizen"),
        ("dinkel", "Dinkel"), ("roggen", "Roggen"), ("gerste", "Gerste"),
        ("malz", "Gerste"), ("hafer", "Hafer"), ("kamut", "Kamut"),
        ("emmer", "Weizen"), ("einkorn", "Weizen"), ("grünkern", "Dinkel"),
        ("gruenkern", "Dinkel"), ("couscous", "Weizen"), ("bulgur", "Weizen"),
        ("grieß", "Weizen"), ("griess", "Weizen"), ("seitan", "Weizen"),
    ]

    /// Anhang II Nr. 8: Schalenfruechte, abschliessend aufgezaehlt.
    static let schalenfruechte: [(wort: String, art: String)] = [
        ("mandel", "Mandel"), ("haselnuss", "Haselnuss"), ("haselnüsse", "Haselnuss"),
        ("walnuss", "Walnuss"), ("walnüsse", "Walnuss"), ("cashew", "Cashew"),
        ("pekan", "Pekannuss"), ("paranuss", "Paranuss"), ("paranüsse", "Paranuss"),
        ("pistazie", "Pistazie"), ("macadamia", "Macadamia"),
        ("queenslandnuss", "Macadamia"),
    ]

    private static func klein(_ s: String) -> String {
        s.folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE")).lowercased()
    }

    /// Alle Arten, die in diesen Zutatennamen vorkommen — sortiert, ohne Doppelte.
    static func arten(code: String, zutatennamen: [String]) -> [String] {
        let tabelle: [(wort: String, art: String)]
        switch code {
        case "A": tabelle = getreide
        case "H": tabelle = schalenfruechte
        default:  return []
        }
        var gefunden: [String] = []
        for name in zutatennamen {
            let n = klein(name)
            for eintrag in tabelle where n.contains(klein(eintrag.wort)) {
                if !gefunden.contains(eintrag.art) { gefunden.append(eintrag.art) }
            }
        }
        return gefunden.sorted()
    }
}

// MARK: - Die Teile des Blattes

struct AushangKopf: Equatable {
    var betrieb: String
    var anschrift: String
    var gericht: String
    var rezeptfassung: String
    var stand: String
    var geprueftVon: String
    var geprueftAm: String
}

struct AushangAllergen: Equatable {
    let code: String
    /// Voller Anhang-II-Wortlaut, bei A und H mit der konkreten Art.
    let text: String
    /// Kam nicht aus der Zutatenrechnung, sondern aus der Schwefelung (Kennzahl 5).
    let ausSchwefelung: Bool
}

struct AushangZutat: Equatable {
    let name: String
    let menge: String
    let einheit: String
    let codes: [String]
}

struct AushangBlatt: Equatable {
    let kopf: AushangKopf
    /// Hervorzuheben nach Art. 21 Abs. 1 b LMIV — der Drucker macht sie fett.
    let allergene: [AushangAllergen]
    /// Klartext nach § 5 Abs. 1 LMZDV. Nie die Kennzahl, nie die E-Nummer.
    let zusatzstoffe: [String]
    /// Faelle ohne uebliche Speisekarten-Kennzahl und sonstige Hinweise.
    let weitereHinweise: [String]
    let zutaten: [AushangZutat]

    var hatAllergene: Bool { !allergene.isEmpty }
}

/// Entweder ein Blatt — oder gar keines, mit Begruendung. Es gibt kein Drittes.
enum AushangErgebnis: Equatable {
    case blatt(AushangBlatt)
    case gesperrt(grund: String)

    var blattOderNil: AushangBlatt? {
        if case .blatt(let b) = self { return b }
        return nil
    }
}

// MARK: - Der Bauer

enum AushangBauer {

    /// Baut das Blatt aus einem gerechneten Ergebnis — oder sperrt.
    ///
    /// Die Reihenfolge der Pruefungen ist Absicht: zuerst die Sperre aus dem
    /// Aufroller (eine offene Zutat), dann die fehlende Art bei A und H. Beides
    /// sind Luecken; beide verhindern das Blatt, aber sie brauchen verschiedene
    /// Saetze, weil der Mensch Verschiedenes tun muss.
    static func baue(ergebnis: AufrollErgebnis, kopf: AushangKopf) -> AushangErgebnis {

        // 1) Die Sperre aus dem Code. Nicht verhandelbar.
        guard ergebnis.istVollstaendig else {
            return .gesperrt(grund: ergebnis.befundSatz)
        }

        // 2) Fehlt die Unterschrift, ist es keine Aufzeichnung (§ 4 Abs. 4 LMIDV).
        let wer = kopf.geprueftVon.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wer.isEmpty else {
            return .gesperrt(grund: "NICHT ABGEZEICHNET — das Blatt ist eine Aufzeichnung "
                             + "nach § 4 Abs. 4 LMIDV und braucht einen Verantwortlichen. "
                             + "Erst prüfen und abzeichnen, dann drucken.")
        }

        // 2b) Der verantwortliche Lebensmittelunternehmer gehoert auf das Blatt
        //     (Art. 8 LMIV). Ohne ihn weiss der Pruefer nicht, wen er fragt.
        let betrieb = kopf.betrieb.trimmingCharacters(in: .whitespacesAndNewlines)
        let anschrift = kopf.anschrift.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !betrieb.isEmpty, !anschrift.isEmpty else {
            return .gesperrt(grund: "BETRIEB FEHLT — auf das Blatt gehören Name und Anschrift "
                             + "des verantwortlichen Lebensmittelunternehmers (Art. 8 LMIV). "
                             + "Einmal in den Betriebseinstellungen eintragen, dann geht es.")
        }

        let zutaten = ergebnis.zeilen.map { zeile in
            AushangZutat(name: zeile.zutat.name,
                         menge: zeile.zutat.menge,
                         einheit: zeile.zutat.einheit,
                         codes: codes(aus: zeile.allergenStand))
        }
        let namen = zutaten.map(\.name)

        // 3) Kennzahl 5 ist der Scharnierfall: "geschwefelt" ist Zusatzstoff-Hinweis
        //    UND Allergen L. L darf nicht untergehen, nur weil 5 schon dasteht.
        let geschwefelt = ergebnis.zusatzstoffNummern.contains(5)
        var codesFuersBlatt = ergebnis.allergene
        if geschwefelt, !codesFuersBlatt.contains("L") { codesFuersBlatt.append("L") }
        codesFuersBlatt.sort()

        // 4) Anhang II: bei A und H die konkrete Art, sonst Luecke.
        var allergene: [AushangAllergen] = []
        for code in codesFuersBlatt {
            guard let w = AnhangII.wortlaute[code] else {
                return .gesperrt(grund: "Unbekannter Allergencode „\(code)“ — er gehört nicht "
                                 + "zu den 14 des Anhangs II. Herkunft klären, bevor etwas gedruckt wird.")
            }
            var text = w.text
            if w.artNoetig {
                let arten = ArtErkennung.arten(code: code, zutatennamen: namen)
                guard !arten.isEmpty else {
                    return .gesperrt(grund: artFehltSatz(code: code))
                }
                text += " — \(arten.joined(separator: ", "))"
            }
            allergene.append(AushangAllergen(
                code: code, text: text,
                ausSchwefelung: geschwefelt && code == "L" && !ergebnis.allergene.contains("L")))
        }

        // 5) Zusatzstoffe im Klartext. Nie die Kennzahl, nie die E-Nummer.
        let zusatzstoffe = ergebnis.zusatzstoffNummern
            .compactMap { ZusatzstoffTabelle.hauskonvention[$0]?.klartext }

        // 6) Was der Aufroller nicht lesen konnte, verschwindet nicht — es steht
        //    als Hinweis da, damit es jemandem auffaellt.
        var hinweise: [String] = []
        let unklar = ergebnis.zeilen.flatMap(\.unklareZusatzstoffe)
        for u in unklar where !hinweise.contains(u) { hinweise.append(u) }

        return .blatt(AushangBlatt(kopf: kopf, allergene: allergene,
                                   zusatzstoffe: zusatzstoffe,
                                   weitereHinweise: hinweise,
                                   zutaten: zutaten))
    }

    /// Fingerabdruck des gerechneten Ergebnisses.
    ///
    /// Eine Unterschrift gilt fuer DAS Ergebnis, das jemand gelesen hat — nicht
    /// fuer das Rezept auf ewig. Haengt danach jemand eine Zutat an, ist die
    /// Abzeichnung hinfaellig, auch wenn der Name darunter noch steht. Ohne
    /// diesen Vergleich traegt irgendwann jemand ein Blatt, das er nie gesehen hat.
    static func fingerabdruck(ergebnis: AufrollErgebnis) -> String {
        let zutaten = ergebnis.zeilen
            .map { "\(ZutatName.normalisiert($0.zutat.name))=\(codes(aus: $0.allergenStand).joined(separator: "+"))" }
            .sorted()
            .joined(separator: "|")
        return [ergebnis.allergene.joined(separator: ","),
                ergebnis.zusatzstoffNummern.map(String.init).joined(separator: ","),
                zutaten].joined(separator: "#")
    }

    static func artFehltSatz(code: String) -> String {
        let was = code == "A" ? "das Getreide (Weizen, Roggen, Gerste, Hafer, Dinkel, Kamut)"
                              : "die Schalenfrucht (Mandel, Haselnuss, Walnuss, Cashew, Pekan, Paranuss, Pistazie, Macadamia)"
        return "KEIN BLATT — Anhang II LMIV verlangt bei \(code) \(was) namentlich. "
            + "Aus den Zutatennamen lässt sich die Art nicht ablesen. "
            + "Trage sie am Zutaten-Stammsatz nach; geraten wird hier nicht."
    }

    private static func codes(aus stand: AllergenStand) -> [String] {
        if case .deklariert(let c) = stand { return c }
        return []
    }
}
