//
//  AllergenAufroller.swift
//  iMOPS-Gastro-Grid
//
//  Rollt Allergene und Zusatzstoffe aus den ZUTATEN eines Rezepts nach oben.
//
//  WARUM DAS EXISTIERT (die Rechtslage, nicht die Meinung):
//  § 4 Abs. 4 Nr. 2 LMIDV erlaubt die muendliche Allergen-Auskunft bei loser Ware
//  nur, wenn "eine schriftliche oder elektronische Aufzeichnung ueber die bei der
//  Herstellung des jeweiligen Lebensmittels verwendeten Zutaten und Verarbeitungs-
//  hilfsstoffe vorliegt" und diese nach Nr. 3 fuer die Behoerde und auf Nachfrage
//  fuer den Gast "unmittelbar und leicht zugaenglich" ist.
//  Diese Datei ist diese Aufzeichnung. Nicht die getippte Liste im AllergenStore.
//
//  § 5 Abs. 2 Nr. 2 LMZDV verlangt, dass Zusatzstoffe "in gleicher Art und Weise und
//  ueber das identische Medium" bereitgestellt werden wie die Allergene.
//  Deswegen rollt dieser Aufroller BEIDES in einem Durchlauf.
//
//  DAS PRINZIP — Regel 1: eine Angabe ist entweder belegt oder sie ist offen.
//  Es gibt hier kein stilles Weglassen. Eine Zutat, die nicht zugeordnet werden
//  kann, und eine Zutat, deren Allergen-Feld leer ist, machen das Ergebnis
//  UNVOLLSTAENDIG. Ein unvollstaendiges Ergebnis darf nie als Aushang gedruckt
//  werden — eine Allergenliste mit einer Luecke ist rechtlich wertlos.
//
//  Kein SwiftUI, kein TheBrain im Kern: der Kern ist eine reine Funktion und
//  damit ausserhalb von Xcode pruefbar. Die Brain-Anbindung steht unten.
//

import Foundation

// MARK: - Namen normalisieren

/// Zutatennamen vergleichbar machen. Bewusst konservativ:
/// Kleinschreibung, Umlaute gefaltet, Satzzeichen weg, Mehrfach-Leerzeichen zu einem.
/// KEIN Singular/Plural-Raten, kein Wortstamm — geraten wird hier nicht.
enum ZutatName {

    static func normalisiert(_ rohtext: String) -> String {
        let gefaltet = rohtext.folding(
            options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive],
            locale: Locale(identifier: "de_DE")
        )
        let erlaubt = gefaltet.map { zeichen -> Character in
            if zeichen.isLetter || zeichen.isNumber { return zeichen }
            return " "
        }
        return String(erlaubt)
            .split(separator: " ", omittingEmptySubsequences: true)
            .joined(separator: " ")
    }

    /// Brain-taugliche Fassung: TheBrain verbietet Leerzeichen in Pfaden
    /// (KernelValidator, Regel HACCP-R01), also werden sie zu Unterstrichen.
    static func schluessel(_ rohtext: String) -> String {
        normalisiert(rohtext).replacingOccurrences(of: " ", with: "_")
    }

    /// Steht `nadel` als ganzes Wort (oder ganze Wortfolge) in `heu`?
    /// Verhindert, dass "Ei" in "Eisbergsalat" trifft.
    static func enthaeltGanzeWorte(_ heu: String, _ nadel: String) -> Bool {
        let heuWorte = heu.split(separator: " ").map(String.init)
        let nadelWorte = nadel.split(separator: " ").map(String.init)
        guard !nadelWorte.isEmpty, nadelWorte.count <= heuWorte.count else { return false }
        for start in 0...(heuWorte.count - nadelWorte.count) {
            if Array(heuWorte[start..<(start + nadelWorte.count)]) == nadelWorte { return true }
        }
        return false
    }
}

// MARK: - Was in einem Stammdaten-Satz steht

/// Ein Stammdaten-Produkt, so weit der Aufroller es braucht.
/// Entspricht ^PRODUKT.{id}.{name,allergene,zusatzstoffe}.
struct AufrollStamm: Equatable {
    let id: String
    let name: String
    /// Rohtext aus dem Stammsatz, z. B. "F, G" oder "Keine" oder "".
    let allergene: String
    /// Rohtext aus dem Stammsatz, z. B. "2,8" (Kennzahlen) oder "".
    let zusatzstoffe: String

    init(id: String, name: String, allergene: String = "", zusatzstoffe: String = "") {
        self.id = id
        self.name = name
        self.allergene = allergene
        self.zusatzstoffe = zusatzstoffe
    }
}

/// Eine Zeile des Rezepts, so wie sie unter ^ZUTAT.{produktID}.{index} liegt.
struct AufrollZutat: Equatable {
    let name: String
    let menge: String
    let einheit: String

    init(name: String, menge: String = "", einheit: String = "") {
        self.name = name
        self.menge = menge
        self.einheit = einheit
    }
}

// MARK: - Befunde

/// Wie eine Zutat zu einem Stammsatz gefunden wurde. Der Weg wird mitprotokolliert,
/// weil ein Vorschlag kein Treffer ist.
enum ZuordnungsWeg: String, Equatable {
    case bestaetigt = "bestaetigte Zuordnung"
    case nameIdentisch = "Name identisch"
}

enum ZutatBefund: Equatable {
    /// Sicher zugeordnet.
    case erkannt(produktID: String, produktName: String, weg: ZuordnungsWeg)
    /// Genau ein Stammsatz passt dem Namen nach teilweise. Das ist ein VORSCHLAG,
    /// kein Treffer — er muss von einem Menschen bestaetigt werden.
    case vorschlag(produktID: String, produktName: String)
    /// Mehrere Stammsaetze passen. Der Mensch entscheidet.
    case mehrdeutig(produktIDs: [String])
    /// Nichts passt.
    case offen
}

/// Der Allergen-Stand eines einzelnen Stammsatzes.
/// WICHTIG: "leer" ist NICHT "keine". Leer heisst: nie deklariert.
enum AllergenStand: Equatable {
    case deklariert([String])   // ["F","G"]
    case keine                  // ausdruecklich als frei deklariert
    case unbekannt              // Feld leer — Luecke
    case unklar(String)         // Text, den wir nicht lesen koennen
}

/// Eine fertige Rezeptzeile mit Herkunft.
struct AufrollZeile: Equatable {
    let zutat: AufrollZutat
    let befund: ZutatBefund
    let allergenStand: AllergenStand
    let zusatzstoffNummern: [Int]
    let unklareZusatzstoffe: [String]

    /// Der Allergen-Stand ist nur dann eine Aussage, wenn die Zutat auch zugeordnet
    /// ist. Sonst nil — damit keine Oberflaeche "nie deklariert" an eine Zutat
    /// schreibt, die sie ueberhaupt nicht gefunden hat.
    var standAnzeige: AllergenStand? {
        guard case .erkannt = befund else { return nil }
        return allergenStand
    }

    /// Traegt diese Zeile das Ergebnis, oder reisst sie ein Loch?
    var istBelegt: Bool {
        guard case .erkannt = befund else { return false }
        switch allergenStand {
        case .deklariert, .keine: return true
        case .unbekannt, .unklar: return false
        }
    }
}

// MARK: - Zusatzstoff-Kennzahlen

/// Die Kennzahlen von der Speisekarte ("2,8") sind eine HAUSKONVENTION, kein Gesetz.
/// Die Nummerierung ist je Betrieb/Bundesland unterschiedlich. Was Gesetz ist, ist
/// der KLARTEXT in § 5 Abs. 1 LMZDV. Darum traegt jeder Eintrag seine Fundstelle,
/// und der Betrieb muss die Tabelle einmal bestaetigen.
struct ZusatzstoffAngabe: Equatable {
    let nummer: Int
    /// Wortlaut, wie er auf der Karte stehen muss.
    let klartext: String
    /// Wo das herkommt.
    let fundstelle: String
}

enum ZusatzstoffTabelle {

    /// Uebliche deutsche Speisekarten-Nummerierung. Default, nicht Dogma.
    static let hauskonvention: [Int: ZusatzstoffAngabe] = [
        1:  .init(nummer: 1,  klartext: "mit Farbstoff",                  fundstelle: "§ 5 Abs. 1 Nr. 1 LMZDV"),
        2:  .init(nummer: 2,  klartext: "mit Konservierungsstoff",        fundstelle: "§ 5 Abs. 1 Nr. 2 LMZDV"),
        3:  .init(nummer: 3,  klartext: "mit Antioxidationsmittel",       fundstelle: "§ 5 Abs. 1 Nr. 3 LMZDV"),
        4:  .init(nummer: 4,  klartext: "mit Geschmacksverstaerker",      fundstelle: "§ 5 Abs. 1 Nr. 5 LMZDV"),
        5:  .init(nummer: 5,  klartext: "geschwefelt",                    fundstelle: "Sulfite: Allergen L, Anhang II LMIV"),
        6:  .init(nummer: 6,  klartext: "geschwaerzt",                    fundstelle: "§ 5 Abs. 1 Nr. 6 LMZDV"),
        7:  .init(nummer: 7,  klartext: "gewachst",                       fundstelle: "§ 5 Abs. 1 Nr. 7 LMZDV"),
        8:  .init(nummer: 8,  klartext: "mit Phosphat",                   fundstelle: "§ 5 Abs. 1 Nr. 8 LMZDV"),
        9:  .init(nummer: 9,  klartext: "mit Suessungsmittel(n)",         fundstelle: "§ 5 Abs. 1 Nr. 9 LMZDV"),
        10: .init(nummer: 10, klartext: "enthaelt eine Phenylalaninquelle", fundstelle: "§ 5 Abs. 1 Nr. 11 LMZDV"),
        11: .init(nummer: 11, klartext: "mit Nitritpoekelsalz",           fundstelle: "§ 5 Abs. 1 Nr. 4a LMZDV"),
        12: .init(nummer: 12, klartext: "mit Nitrat",                     fundstelle: "§ 5 Abs. 1 Nr. 4b LMZDV"),
        13: .init(nummer: 13, klartext: "chininhaltig",                   fundstelle: "Anhang III Nr. 4.1 LMIV"),
        14: .init(nummer: 14, klartext: "koffeinhaltig",                  fundstelle: "Anhang III Nr. 4.2 LMIV"),
    ]

    /// Angaben aus § 5 Abs. 1 LMZDV, fuer die es keine uebliche Kennzahl gibt.
    /// Sie fallen sonst stillschweigend hinten runter.
    static let ohneKennzahl: [ZusatzstoffAngabe] = [
        .init(nummer: 0, klartext: "auf der Grundlage von ... (Tafelsuessen)",
              fundstelle: "§ 5 Abs. 1 Nr. 10 LMZDV"),
        .init(nummer: 0, klartext: "kann bei uebermaessigem Verzehr abfuehrend wirken",
              fundstelle: "§ 5 Abs. 1 Nr. 12 LMZDV"),
    ]
}

// MARK: - Das Ergebnis

struct AufrollErgebnis: Equatable {
    let rezeptID: String
    let rezeptName: String
    /// Allergencodes, sortiert, ohne Doppelte.
    let allergene: [String]
    let zusatzstoffNummern: [Int]
    let zeilen: [AufrollZeile]

    /// Zutaten, die keinem Stammsatz zugeordnet sind.
    var offeneZutaten: [String] {
        zeilen.filter {
            if case .erkannt = $0.befund { return false }
            return true
        }.map(\.zutat.name)
    }

    /// Zugeordnete Zutaten, deren Allergen-Feld leer oder unlesbar ist.
    var undeklarierteZutaten: [String] {
        zeilen.filter { zeile in
            guard case .erkannt = zeile.befund else { return false }
            switch zeile.allergenStand {
            case .unbekannt, .unklar: return true
            case .deklariert, .keine: return false
            }
        }.map(\.zutat.name)
    }

    /// Nur ein lueckenloses Ergebnis darf als Aushang oder Karte raus.
    /// § 4 Abs. 4 Nr. 2 LMIDV will die Aufzeichnung ueber die VERWENDETEN Zutaten —
    /// eine fehlende Zutat macht die Aussage unbrauchbar.
    var istVollstaendig: Bool {
        !zeilen.isEmpty && zeilen.allSatisfy(\.istBelegt)
    }

    /// Klartext-Angaben nach § 5 Abs. 1 LMZDV, abgeleitet aus den Kennzahlen.
    var zusatzstoffKlartext: [String] {
        zusatzstoffNummern.compactMap { ZusatzstoffTabelle.hauskonvention[$0]?.klartext }
    }

    /// Ein Satz fuer den Menschen — und fuer das Protokoll.
    var befundSatz: String {
        if zeilen.isEmpty { return "Kein Rezept hinterlegt: nichts aufzurollen." }
        if istVollstaendig {
            let liste = allergene.isEmpty ? "keine der 14" : allergene.joined(separator: ", ")
            return "Vollstaendig aus \(zeilen.count) Zutaten gerechnet: \(liste)."
        }
        var teile: [String] = []
        if !offeneZutaten.isEmpty {
            teile.append("\(offeneZutaten.count) Zutat(en) ohne Stammsatz: \(offeneZutaten.joined(separator: ", "))")
        }
        if !undeklarierteZutaten.isEmpty {
            teile.append("\(undeklarierteZutaten.count) Zutat(en) ohne Allergen-Angabe: \(undeklarierteZutaten.joined(separator: ", "))")
        }
        return "UNVOLLSTAENDIG — nicht als Aushang verwenden. " + teile.joined(separator: "; ") + "."
    }
}

// MARK: - Der Aufroller

enum AllergenAufroller {

    /// Die 14 EU-Allergene als Codes. Haelt sich an Allergen.swift (A–N);
    /// AllergenAufrollerTests prueft, dass beide Listen nie auseinanderlaufen.
    static let gueltigeCodes: Set<String> = ["A","B","C","D","E","F","G","H","I","J","K","L","M","N"]

    /// Woerter, die "ausdruecklich frei von den 14" bedeuten.
    static let keineWoerter: Set<String> = ["keine", "kein", "keines", "nein", "ohne", "frei", "-", "0", "none"]

    // MARK: Lesen der Stammdaten-Felder

    static func allergenStand(aus rohtext: String) -> AllergenStand {
        let text = rohtext.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return .unbekannt }

        let teile = text
            .split(whereSeparator: { ",;/|".contains($0) || $0.isWhitespace })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var codes: [String] = []
        var sahKeine = false
        var unlesbar: [String] = []

        for teil in teile {
            if keineWoerter.contains(teil.lowercased()) { sahKeine = true; continue }
            let gross = teil.uppercased()
            if gueltigeCodes.contains(gross) { codes.append(gross); continue }
            unlesbar.append(teil)
        }

        if !unlesbar.isEmpty { return .unklar(unlesbar.joined(separator: ", ")) }
        if !codes.isEmpty { return .deklariert(Array(Set(codes)).sorted()) }
        if sahKeine { return .keine }
        return .unbekannt
    }

    static func zusatzstoffNummern(aus rohtext: String) -> (nummern: [Int], unklar: [String]) {
        let text = rohtext.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return ([], []) }

        let teile = text
            .split(whereSeparator: { ",;/|".contains($0) || $0.isWhitespace })
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var nummern: [Int] = []
        var unklar: [String] = []
        for teil in teile {
            if keineWoerter.contains(teil.lowercased()) { continue }
            guard let n = Int(teil), ZusatzstoffTabelle.hauskonvention[n] != nil else {
                unklar.append(teil); continue
            }
            nummern.append(n)
        }
        return (Array(Set(nummern)).sorted(), unklar)
    }

    // MARK: Zuordnung Zutat -> Stammsatz

    /// `bestaetigt` ist die Karteikarte: normalisierter Zutatenname -> Produkt-ID.
    /// Was ein Mensch einmal bestaetigt hat, wird nicht wieder geraten.
    static func zuordne(
        zutat: AufrollZutat,
        stammdaten: [AufrollStamm],
        bestaetigt: [String: String] = [:]
    ) -> ZutatBefund {
        let gesucht = ZutatName.normalisiert(zutat.name)
        if gesucht.isEmpty { return .offen }

        if let id = bestaetigt[gesucht], let stamm = stammdaten.first(where: { $0.id == id }) {
            return .erkannt(produktID: stamm.id, produktName: stamm.name, weg: .bestaetigt)
        }

        let exakt = stammdaten.filter { ZutatName.normalisiert($0.name) == gesucht }
        if exakt.count == 1 {
            return .erkannt(produktID: exakt[0].id, produktName: exakt[0].name, weg: .nameIdentisch)
        }
        if exakt.count > 1 {
            return .mehrdeutig(produktIDs: exakt.map(\.id).sorted())
        }

        let teilweise = stammdaten.filter { stamm in
            let kandidat = ZutatName.normalisiert(stamm.name)
            guard !kandidat.isEmpty else { return false }
            return ZutatName.enthaeltGanzeWorte(gesucht, kandidat)
                || ZutatName.enthaeltGanzeWorte(kandidat, gesucht)
        }
        if teilweise.count == 1 {
            return .vorschlag(produktID: teilweise[0].id, produktName: teilweise[0].name)
        }
        if teilweise.count > 1 {
            return .mehrdeutig(produktIDs: teilweise.map(\.id).sorted())
        }
        return .offen
    }

    // MARK: Der Durchlauf

    /// Rollt ein Rezept auf. Reine Funktion: gleiche Eingabe, gleiches Ergebnis.
    static func rolle(
        rezeptID: String,
        rezeptName: String,
        zutaten: [AufrollZutat],
        stammdaten: [AufrollStamm],
        bestaetigt: [String: String] = [:]
    ) -> AufrollErgebnis {

        var zeilen: [AufrollZeile] = []
        var codes = Set<String>()
        var nummern = Set<Int>()

        for zutat in zutaten {
            let befund = zuordne(zutat: zutat, stammdaten: stammdaten, bestaetigt: bestaetigt)

            var stand: AllergenStand = .unbekannt
            var zNummern: [Int] = []
            var zUnklar: [String] = []

            if case .erkannt(let id, _, _) = befund,
               let stamm = stammdaten.first(where: { $0.id == id }) {
                stand = allergenStand(aus: stamm.allergene)
                let z = zusatzstoffNummern(aus: stamm.zusatzstoffe)
                zNummern = z.nummern
                zUnklar = z.unklar

                // Nur BELEGTE Zeilen tragen zum Ergebnis bei. Eine Zeile mit
                // unbekanntem Stand darf das Ergebnis nicht stillschweigend fuellen.
                if case .deklariert(let c) = stand { codes.formUnion(c) }
                nummern.formUnion(zNummern)
            }

            zeilen.append(AufrollZeile(
                zutat: zutat,
                befund: befund,
                allergenStand: stand,
                zusatzstoffNummern: zNummern,
                unklareZusatzstoffe: zUnklar
            ))
        }

        return AufrollErgebnis(
            rezeptID: rezeptID,
            rezeptName: rezeptName,
            allergene: codes.sorted(),
            zusatzstoffNummern: nummern.sorted(),
            zeilen: zeilen
        )
    }

    // MARK: Abgleich mit der getippten Liste

    /// Vergleicht das gerechnete Ergebnis mit dem, was ein Mensch im AllergenStore
    /// eingetippt hat. Das Ergebnis wird NIE automatisch ueberschrieben — der
    /// Unterschied wird gezeigt. (Belege-Pruefer-Muster: zwei Quellen, eine Differenz.)
    struct Abgleich: Equatable {
        let nurGetippt: [String]    // steht in der Handliste, nicht im Rezept
        let nurGerechnet: [String]  // kommt aus den Zutaten, fehlt in der Handliste
        var stimmig: Bool { nurGetippt.isEmpty && nurGerechnet.isEmpty }
    }

    static func abgleich(gerechnet: AufrollErgebnis, getippt: [String]) -> Abgleich {
        let g = Set(gerechnet.allergene)
        let h = Set(getippt.map { $0.trimmingCharacters(in: .whitespaces).uppercased() }
                           .filter { gueltigeCodes.contains($0) })
        return Abgleich(nurGetippt: h.subtracting(g).sorted(),
                        nurGerechnet: g.subtracting(h).sorted())
    }
}
