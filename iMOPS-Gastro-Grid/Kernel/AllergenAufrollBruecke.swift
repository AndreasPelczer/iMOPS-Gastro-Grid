//
//  AllergenAufrollBruecke.swift
//  iMOPS-Gastro-Grid
//
//  Verbindet den reinen AllergenAufroller mit TheBrain.
//  Getrennte Datei, damit der Kern ohne Xcode pruefbar bleibt.
//
//  Gelesen wird:
//    ^PRODUKT.{id}.{name,allergene,zusatzstoffe}   (Stammdaten)
//    ^ZUTAT.{rezeptID}.{index}.{name,menge,einheit} (die Rezeptzeilen)
//    ^ZUTATMAP.{schluessel}                         (bestaetigte Zuordnungen)
//
//  Geschrieben wird:
//    ^AUFROLL.{rezeptID}.ENTHAELT        = "A,C,G"
//    ^AUFROLL.{rezeptID}.ZUSATZ          = "2,8"
//    ^AUFROLL.{rezeptID}.VOLLSTAENDIG    = "true" / "false"
//    ^AUFROLL.{rezeptID}.OFFEN           = "Butterschmalz,Rinderfond"
//    ^AUFROLL.{rezeptID}.UNDEKLARIERT    = "Petersilie"
//    ^AUFROLL.{rezeptID}.BEFUND          = der Satz fuer den Menschen
//    ^AUFROLL.{rezeptID}.GERECHNET       = ISO-Datum
//    ^AUFROLL.{rezeptID}.GERECHNET_VON   = User-ID
//    ^AUFROLL.{rezeptID}.ZEILEN          = Anzahl
//    ^AUFROLL.{rezeptID}.GEPRUEFT_VON    = wer abgezeichnet hat
//    ^AUFROLL.{rezeptID}.GEPRUEFT_AM     = ISO-Datum
//    ^AUFROLL.{rezeptID}.GEPRUEFT_STAND  = Fingerabdruck des abgezeichneten Ergebnisses
//
//  Die getippte Liste in ^ALLERGEN.REZEPT.* wird NICHT angefasst.
//  Zwei Quellen, eine sichtbare Differenz — entschieden wird von Hand.
//

import Foundation

@available(iOS 17.0, *)
enum AllergenAufrollBruecke {

    // MARK: - Lesen

    /// Stammdaten aus dem Kernel in die Form des Aufrollers bringen.
    static func stammdaten() -> [AufrollStamm] {
        KernelProduct.loadAll().map {
            AufrollStamm(id: $0.id, name: $0.name,
                         allergene: $0.allergene, zusatzstoffe: $0.zusatzstoffe)
        }
    }

    /// Die Rezeptzeilen eines Produkts.
    static func zutaten(rezeptID: String) -> [AufrollZutat] {
        KernelIngredient.loadForProduct(productID: rezeptID).map {
            AufrollZutat(name: $0.name, menge: $0.menge, einheit: $0.einheit)
        }
    }

    /// Karteikarte der bestaetigten Zuordnungen: normalisierter Name -> Produkt-ID.
    static func bestaetigteZuordnungen() -> [String: String] {
        let brain = TheBrain.shared
        var karte: [String: String] = [:]
        for key in brain.keys(prefix: "^ZUTATMAP.") {
            guard let id: String = brain.get(key), !id.isEmpty else { continue }
            let schluessel = String(key.dropFirst("^ZUTATMAP.".count))
            // Zurueck in die Normalform des Aufrollers (Unterstrich -> Leerzeichen)
            karte[schluessel.replacingOccurrences(of: "_", with: " ")] = id
        }
        return karte
    }

    // MARK: - Rechnen

    /// Rollt ein Rezept auf, schreibt das Ergebnis in den Kernel und protokolliert es.
    /// Gibt nil zurueck, wenn es das Produkt nicht gibt.
    @discardableResult
    static func rolleAuf(rezeptID: String, schreiben: Bool = true) -> AufrollErgebnis? {
        guard let rezept = KernelProduct.load(id: rezeptID) else { return nil }

        let ergebnis = AllergenAufroller.rolle(
            rezeptID: rezeptID,
            rezeptName: rezept.name,
            zutaten: zutaten(rezeptID: rezeptID),
            stammdaten: stammdaten(),
            bestaetigt: bestaetigteZuordnungen()
        )

        if schreiben { speichere(ergebnis) }
        return ergebnis
    }

    /// Alle Produkte, die ueberhaupt Zutaten haben, in einem Durchlauf.
    @discardableResult
    static func rolleAlleAuf() -> [AufrollErgebnis] {
        KernelProduct.loadAll()
            .filter { !KernelIngredient.loadForProduct(productID: $0.id).isEmpty }
            .compactMap { rolleAuf(rezeptID: $0.id) }
    }

    // MARK: - Schreiben

    static func speichere(_ e: AufrollErgebnis) {
        let brain = TheBrain.shared
        let p = "^AUFROLL.\(e.rezeptID)"
        let df = ISO8601DateFormatter()
        df.formatOptions = [.withInternetDateTime]
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("\(p).ENTHAELT", e.allergene.joined(separator: ","))
        brain.set("\(p).ZUSATZ", e.zusatzstoffNummern.map(String.init).joined(separator: ","))
        brain.set("\(p).VOLLSTAENDIG", e.istVollstaendig ? "true" : "false")
        brain.set("\(p).OFFEN", e.offeneZutaten.joined(separator: ","))
        brain.set("\(p).UNDEKLARIERT", e.undeklarierteZutaten.joined(separator: ","))
        brain.set("\(p).BEFUND", e.befundSatz)
        brain.set("\(p).ZEILEN", String(e.zeilen.count))
        brain.set("\(p).GERECHNET", df.string(from: Date()))
        brain.set("\(p).GERECHNET_VON", userId)

        brain.auditTrail?.log(
            action: e.istVollstaendig ? "AUFROLL_VOLLSTAENDIG" : "AUFROLL_LUECKENHAFT",
            key: p,
            userId: userId,
            details: e.befundSatz,
            actorType: "system",
            objectType: "Allergen",
            objectId: e.rezeptID,
            result: e.istVollstaendig ? "OK" : "INCOMPLETE",
            reason: e.istVollstaendig ? nil : "Luecke in der Zutatenkette (§ 4 Abs. 4 Nr. 2 LMIDV)"
        )
    }

    /// Gespeichertes Ergebnis zurueckholen, ohne neu zu rechnen.
    static func gespeichert(rezeptID: String) -> (allergene: [String], zusatz: [Int],
                                                  vollstaendig: Bool, befund: String,
                                                  gerechnet: String)? {
        let brain = TheBrain.shared
        let p = "^AUFROLL.\(rezeptID)"
        guard let gerechnet: String = brain.get("\(p).GERECHNET") else { return nil }
        let a: String = brain.get("\(p).ENTHAELT") ?? ""
        let z: String = brain.get("\(p).ZUSATZ") ?? ""
        let v: String = brain.get("\(p).VOLLSTAENDIG") ?? "false"
        return (
            allergene: a.isEmpty ? [] : a.components(separatedBy: ","),
            zusatz: z.isEmpty ? [] : z.components(separatedBy: ",").compactMap(Int.init),
            vollstaendig: v == "true",
            befund: brain.get("\(p).BEFUND") ?? "",
            gerechnet: gerechnet
        )
    }

    // MARK: - Zuordnung bestaetigen

    /// Ein Mensch bestaetigt: "diese Zutat ist dieses Produkt."
    /// Danach wird fuer diesen Namen nie wieder geraten.
    static func bestaetige(zutatName: String, produktID: String) {
        let brain = TheBrain.shared
        let schluessel = ZutatName.schluessel(zutatName)
        guard !schluessel.isEmpty, !produktID.isEmpty else { return }
        let userId: String = brain.get("^NAV.ACTIVE_USER") ?? "SYSTEM"

        brain.set("^ZUTATMAP.\(schluessel)", produktID)
        brain.auditTrail?.log(
            action: "ZUTAT_ZUGEORDNET",
            key: "^ZUTATMAP.\(schluessel)",
            userId: userId,
            details: "'\(zutatName)' -> Produkt \(produktID)",
            actorType: "user",
            objectType: "Zuordnung",
            objectId: produktID,
            result: "OK"
        )
    }

    static func loeseZuordnung(zutatName: String) {
        let schluessel = ZutatName.schluessel(zutatName)
        guard !schluessel.isEmpty else { return }
        TheBrain.shared.kill("^ZUTATMAP.\(schluessel)")
    }

    // MARK: - Abgleich mit der Handliste

    /// Vergleicht das Gerechnete mit dem, was im AllergenStore getippt steht.
    ///
    /// BEWUSST ueber den NAMEN gesucht, nicht ueber die ID: der AllergenStore legt
    /// seine Rezepte unter einer eigenen 8-stelligen UUID ab (addRezept), die mit
    /// der Produkt-ID nichts zu tun hat. Solange die Handliste keine produktID
    /// mitfuehrt, ist der Name die einzige Bruecke zwischen beiden Listen.
    /// -> offener Punkt: ^ALLERGEN.REZEPT.{id}.PRODUKT_ID nachziehen.
    static func abgleichMitHandliste(rezeptID: String, store: AllergenStore)
        -> (ergebnis: AufrollErgebnis,
            abgleich: AllergenAufroller.Abgleich,
            handlisteGefunden: Bool)? {
        guard let ergebnis = rolleAuf(rezeptID: rezeptID, schreiben: false) else { return nil }
        store.refresh()
        let gesucht = ZutatName.normalisiert(ergebnis.rezeptName)
        let treffer = store.rezepte.first { ZutatName.normalisiert($0.name) == gesucht }
        return (ergebnis,
                AllergenAufroller.abgleich(gerechnet: ergebnis, getippt: treffer?.enthaelt ?? []),
                treffer != nil)
    }

    // MARK: - Die Pruef-Unterschrift (§ 4 Abs. 4 LMIDV)

    /// Zeichnet das AKTUELLE Ergebnis ab. Mitgeschrieben wird ein Fingerabdruck
    /// des Ergebnisses — nicht aus Misstrauen, sondern weil eine Unterschrift
    /// fuer das gilt, was jemand gelesen hat. Haengt danach jemand eine Zutat
    /// an, ist sie hinfaellig und muss neu geleistet werden.
    @discardableResult
    static func zeichneAb(rezeptID: String, von: String, jetzt: Date = Date()) -> Bool {
        guard let ergebnis = rolleAuf(rezeptID: rezeptID, schreiben: false) else { return false }
        let wer = von.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wer.isEmpty else { return false }
        // Man kann nichts abzeichnen, was Luecken hat. Sonst steht auf dem
        // Bildschirm eine Unterschrift ueber einem gesperrten Blatt — und
        // irgendwann glaubt jemand der Unterschrift statt der Sperre.
        guard ergebnis.istVollstaendig else { return false }
        let brain = TheBrain.shared
        let p = "^AUFROLL.\(rezeptID)"
        brain.set("\(p).GEPRUEFT_VON", wer)
        brain.set("\(p).GEPRUEFT_AM", ISO8601DateFormatter().string(from: jetzt))
        brain.set("\(p).GEPRUEFT_STAND", AushangBauer.fingerabdruck(ergebnis: ergebnis))
        return true
    }

    /// Die gueltige Unterschrift, oder nil. Nil heisst entweder "nie abgezeichnet"
    /// oder "seitdem hat sich das Rezept geaendert" — `istHinfaellig` sagt, welches.
    static func unterschrift(rezeptID: String, zu ergebnis: AufrollErgebnis)
        -> (von: String, am: String, istHinfaellig: Bool)? {
        let brain = TheBrain.shared
        let p = "^AUFROLL.\(rezeptID)"
        guard let von: String = brain.get("\(p).GEPRUEFT_VON"), !von.isEmpty else { return nil }
        let am: String = brain.get("\(p).GEPRUEFT_AM") ?? ""
        let stand: String = brain.get("\(p).GEPRUEFT_STAND") ?? ""
        let jetzt = AushangBauer.fingerabdruck(ergebnis: ergebnis)
        return (von, am, stand != jetzt)
    }

    /// Nimmt die Abzeichnung zurueck — zum Beispiel, wenn sie hinfaellig wurde.
    static func unterschriftLoeschen(rezeptID: String) {
        let brain = TheBrain.shared
        let p = "^AUFROLL.\(rezeptID)"
        brain.kill("\(p).GEPRUEFT_VON")
        brain.kill("\(p).GEPRUEFT_AM")
        brain.kill("\(p).GEPRUEFT_STAND")
    }
}
