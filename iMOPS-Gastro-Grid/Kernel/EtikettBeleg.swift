//
//  EtikettBeleg.swift
//  iMOPS-Gastro-Grid
//
//  Der Weg vom gelesenen Etikett in den Zutatenstamm — mit Beleg (29.11.2026).
//
//  Die Regel, die diese Datei durchsetzt: ein Scan ist ein VORSCHLAG.
//  Erst wenn ein Mensch angekreuzt hat, wird geschrieben. Und was geschrieben
//  wird, hinterlaesst eine Spur, die man spaeter vorzeigen kann:
//  Foto, Rohtext, Datum, Name — § 4 Abs. 4 Nr. 2 LMIDV verlangt eine
//  Aufzeichnung ueber die verwendeten Zutaten, keine Behauptung.
//
//  Schluessel:
//    ^ETIKETT.{produktID}.{belegID}.DATUM        ISO
//    ^ETIKETT.{produktID}.{belegID}.VON          Name des Menschen
//    ^ETIKETT.{produktID}.{belegID}.VORHER       "A,G" — was im Stamm stand
//    ^ETIKETT.{produktID}.{belegID}.NACHHER      "A,G" — was er bestaetigt hat
//    ^ETIKETT.{produktID}.{belegID}.BILD         Dateiname im Dokumentenordner
//    ^ETIKETT.{produktID}.{belegID}.TEXT         der erkannte Rohtext
//    ^ETIKETT.{produktID}.{belegID}.HERVORGEHOBEN  "ja" / "nein"
//    ^ETIKETT.{produktID}.{belegID}.OFFEN        Begriffe ohne Hervorhebung
//

import Foundation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "EtikettBeleg")

// MARK: - Was sich aendert, bevor es sich aendert

/// Der Unterschied zwischen dem, was im Stamm steht, und dem, was der
/// Mensch gerade bestaetigen will. Wird VOR dem Speichern angezeigt —
/// nichts faellt still weg.
struct EtikettUnterschied: Equatable {
    let bleibt: [String]
    let kommtDazu: [String]
    let faelltWeg: [String]

    var istAenderung: Bool { !kommtDazu.isEmpty || !faelltWeg.isEmpty }
}

// MARK: - Ein Beleg

struct EtikettBelegSatz: Equatable, Identifiable {
    let id: String              // belegID
    let produktID: String
    let datum: String
    let von: String
    let vorher: [String]
    let nachher: [String]
    let bildDatei: String
    let text: String
    let hervorhebungBrauchbar: Bool
    let offeneHervorhebungen: [String]
}

enum EtikettBeleg {

    // MARK: Reine Rechnerei (ohne TheBrain, ohne Dateien)

    /// Codes aus dem Stammfeld lesen. "Keine" heisst ausdruecklich *keine*,
    /// "" heisst *unbekannt* — beides ergibt hier eine leere Liste, der
    /// Unterschied steckt in `istDeklariert`.
    static func codes(aus feld: String) -> [String] {
        let roh = feld.split(separator: ",").map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        }
        return roh.filter { !$0.isEmpty && $0 != "KEINE" && $0 != "NONE" }
            .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
            .sorted()
    }

    /// Hat zu diesem Feld ueberhaupt jemand etwas gesagt?
    static func istDeklariert(_ feld: String) -> Bool {
        !feld.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Was im Stammfeld stehen soll. Leere Bestaetigung ist eine AUSSAGE
    /// ("auf dem Etikett steht keines der 14"), nicht eine Luecke —
    /// deshalb "Keine" und nicht "".
    static func feld(aus codes: [String]) -> String {
        codes.isEmpty ? "Keine" : codes.sorted().joined(separator: ",")
    }

    static func unterschied(vorher: [String], bestaetigt: [String]) -> EtikettUnterschied {
        let a = Set(vorher), b = Set(bestaetigt)
        return EtikettUnterschied(
            bleibt: a.intersection(b).sorted(),
            kommtDazu: b.subtracting(a).sorted(),
            faelltWeg: a.subtracting(b).sorted()
        )
    }

    /// Pfadsicher: keine Punkte, keine Leerzeichen — sonst zerlegt
    /// `KernelValidator` den Schluessel an der falschen Stelle.
    static func belegID(_ datum: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMddHHmmss"
        f.timeZone = TimeZone.current
        return "B" + f.string(from: datum)
    }

    // MARK: Schreiben

    /// Schreibt den Beleg und — erst danach — den Stammsatz.
    /// Reihenfolge mit Absicht: lieber ein Beleg ohne Aenderung als eine
    /// Aenderung ohne Beleg.
    @discardableResult
    static func bestaetigen(produktID: String,
                            bestaetigteCodes: [String],
                            von: String,
                            rohtext: String,
                            hervorhebungBrauchbar: Bool,
                            offeneHervorhebungen: [String],
                            bildDaten: Data?,
                            jetzt: Date = Date()) -> EtikettBelegSatz? {
        let brain = TheBrain.shared
        guard !produktID.isEmpty, KernelProduct.load(id: produktID) != nil else {
            logger.error("Produkt nicht gefunden, nichts geschrieben.")
            return nil
        }

        let belegID = Self.belegID(jetzt)
        let vorherFeld: String = brain.get("^PRODUKT.\(produktID).allergene") ?? ""
        let vorher = codes(aus: vorherFeld)
        let nachher = bestaetigteCodes.map { $0.uppercased() }.sorted()

        let bildDatei = bildDaten.flatMap { bildSichern($0, belegID: belegID) } ?? ""

        let p = "^ETIKETT.\(produktID).\(belegID)"
        brain.set("\(p).DATUM", ISO8601DateFormatter().string(from: jetzt))
        brain.set("\(p).VON", von.isEmpty ? "unbekannt" : von)
        brain.set("\(p).VORHER", vorherFeld)
        brain.set("\(p).NACHHER", feld(aus: nachher))
        brain.set("\(p).BILD", bildDatei)
        brain.set("\(p).TEXT", String(rohtext.prefix(4000)))
        brain.set("\(p).HERVORGEHOBEN", hervorhebungBrauchbar ? "ja" : "nein")
        brain.set("\(p).OFFEN", offeneHervorhebungen.joined(separator: ","))

        // Erst jetzt der Stamm.
        KernelProduct.updateField(id: produktID, field: "allergene", value: feld(aus: nachher))

        logger.info("Etikett bestaetigt fuer \(produktID, privacy: .public): \(feld(aus: nachher), privacy: .public)")

        return EtikettBelegSatz(id: belegID, produktID: produktID,
                                datum: ISO8601DateFormatter().string(from: jetzt),
                                von: von, vorher: vorher, nachher: nachher,
                                bildDatei: bildDatei, text: rohtext,
                                hervorhebungBrauchbar: hervorhebungBrauchbar,
                                offeneHervorhebungen: offeneHervorhebungen)
    }

    // MARK: Lesen

    static func belege(produktID: String) -> [EtikettBelegSatz] {
        let brain = TheBrain.shared
        let prefix = "^ETIKETT.\(produktID)."
        var ids = Set<String>()
        for key in brain.keys(prefix: prefix) {
            let teile = key.components(separatedBy: ".")
            if teile.count >= 4 { ids.insert(teile[2]) }
        }
        return ids.sorted(by: >).map { id in
            let p = "\(prefix)\(id)"
            let offen: String = brain.get("\(p).OFFEN") ?? ""
            return EtikettBelegSatz(
                id: id, produktID: produktID,
                datum: brain.get("\(p).DATUM") ?? "",
                von: brain.get("\(p).VON") ?? "",
                vorher: codes(aus: brain.get("\(p).VORHER") ?? ""),
                nachher: codes(aus: brain.get("\(p).NACHHER") ?? ""),
                bildDatei: brain.get("\(p).BILD") ?? "",
                text: brain.get("\(p).TEXT") ?? "",
                hervorhebungBrauchbar: (brain.get("\(p).HERVORGEHOBEN") ?? "") == "ja",
                offeneHervorhebungen: offen.isEmpty ? [] : offen.components(separatedBy: ",")
            )
        }
    }

    // MARK: Das Foto

    static var belegOrdner: URL? {
        guard let docs = FileManager.default.urls(for: .documentDirectory,
                                                  in: .userDomainMask).first else { return nil }
        let ordner = docs.appendingPathComponent("Etiketten", isDirectory: true)
        if !FileManager.default.fileExists(atPath: ordner.path) {
            try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        }
        return ordner
    }

    static func bildSichern(_ daten: Data, belegID: String) -> String? {
        guard let ordner = belegOrdner else { return nil }
        let name = "\(belegID).jpg"
        do {
            try daten.write(to: ordner.appendingPathComponent(name))
            return name
        } catch {
            logger.error("Beleg-Foto nicht gespeichert: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    static func bildPfad(_ datei: String) -> URL? {
        guard !datei.isEmpty, let ordner = belegOrdner else { return nil }
        return ordner.appendingPathComponent(datei)
    }
}
