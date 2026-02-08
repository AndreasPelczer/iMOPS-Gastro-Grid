//
//  EskalationsService.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.6: Zeitlimit & Eskalation
//
//  Ampel-Logik:  < 80% = gruen, 80-100% = gelb, > 100% = rot
//  Stille-Eskalation: 2h Ping, 4h Dispatcher, 8h Kritisch
//  Blocker-Beschleunigung: mit Blocker = halbe Eskalationszeit
//
//  "Kein unnötiger Druck bei ruhigem Lauf,
//   aber echte Aufmerksamkeit bei Risiko."
//

import Foundation
import CoreData

// MARK: - Ampel

enum ZeitAmpel: String {
    case gruen = "gruen"
    case gelb = "gelb"
    case rot = "rot"

    var sfSymbol: String {
        switch self {
        case .gruen: return "circle.fill"
        case .gelb: return "exclamationmark.triangle.fill"
        case .rot: return "flame.fill"
        }
    }
}

// MARK: - Eskalationsstufe

enum Eskalationsstufe: Int {
    case keine = 0
    case ping = 1        // Sanfter Hinweis ("Alles ok?")
    case dispatcher = 2  // Eskalation an Dispatcher
    case kritisch = 3    // Event wird "Kritisch"
}

// MARK: - EskalationsService

@available(iOS 17.0, *)
struct EskalationsService {

    private let context: NSManagedObjectContext
    private let brain = TheBrain.shared

    // Konfigurierbare Schwellenwerte
    private let gelbSchwelle: Double = 0.80    // 80%
    private let rotSchwelle: Double = 1.0      // 100%

    private let stilleBasiszeitSekunden: TimeInterval = 4 * 60 * 60  // 4h
    private let pingSchwelleFaktor: Double = 0.5     // 2h = 50% von Basis
    private let kritischSchwelleFaktor: Double = 2.0 // 8h = 200% von Basis

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    // MARK: - Ampel berechnen

    /// Berechnet die Zeitampel fuer einen Arbeitsschritt (Zuordnung).
    func zeitAmpel(zuordnung: Zuordnung) -> ZeitAmpel {
        guard let schritt = zuordnung.schritt,
              schritt.zeitvorgabe > 0,
              let start = zuordnung.startZeit else {
            return .gruen
        }

        let sollMinuten = Double(schritt.zeitvorgabe)
        let verbrauchtMinuten = Date().timeIntervalSince(start) / 60.0
        let anteil = verbrauchtMinuten / sollMinuten

        if anteil > rotSchwelle { return .rot }
        if anteil > gelbSchwelle { return .gelb }
        return .gruen
    }

    /// Berechnet die Zeitampel fuer einen gesamten Einsatz.
    func zeitAmpel(einsatz: Einsatz) -> ZeitAmpel {
        guard let start = einsatz.start, let ende = einsatz.ende else {
            return .gruen
        }

        let gesamtDauer = ende.timeIntervalSince(start)
        guard gesamtDauer > 0 else { return .gruen }

        let verbraucht = Date().timeIntervalSince(start)
        let anteil = verbraucht / gesamtDauer

        if anteil > rotSchwelle { return .rot }
        if anteil > gelbSchwelle { return .gelb }
        return .gruen
    }

    /// Verbleibende Zeit in Minuten fuer einen Einsatz (nil wenn kein Zeitfenster).
    func verbleibendeMinuten(einsatz: Einsatz) -> Int? {
        guard let ende = einsatz.ende else { return nil }
        let diff = ende.timeIntervalSince(Date()) / 60.0
        return max(0, Int(diff))
    }

    /// Zeitfortschritt als Prozentwert (0.0 - 1.0+) fuer einen Einsatz.
    func zeitFortschritt(einsatz: Einsatz) -> Double? {
        guard let start = einsatz.start, let ende = einsatz.ende else { return nil }
        let gesamt = ende.timeIntervalSince(start)
        guard gesamt > 0 else { return nil }
        return Date().timeIntervalSince(start) / gesamt
    }

    // MARK: - Stille-Eskalation

    /// Berechnet die Eskalationszeit in Sekunden.
    /// Mit offenem Blocker = halbe Zeit (Blocker-Beschleunigung).
    func berechneEskalationszeit(einsatz: Einsatz) -> TimeInterval {
        let hatBlocker = einsatz.schritteArray.contains { $0.schrittStatus == .blockiert }
        if hatBlocker {
            return stilleBasiszeitSekunden * 0.5 // 2h statt 4h
        }
        return stilleBasiszeitSekunden
    }

    /// Berechnet die aktuelle Eskalationsstufe basierend auf Stille.
    func eskalationsstufe(einsatz: Einsatz) -> Eskalationsstufe {
        let letzteAktion = letzteAktionZeit(einsatz: einsatz)
        guard let letzte = letzteAktion else { return .keine }

        let stilleSekunden = Date().timeIntervalSince(letzte)
        let basisZeit = berechneEskalationszeit(einsatz: einsatz)

        // Stille-Stufen: Ping bei 50% Basis, Dispatcher bei 100%, Kritisch bei 200%
        if stilleSekunden >= basisZeit * kritischSchwelleFaktor {
            return .kritisch
        }
        if stilleSekunden >= basisZeit {
            return .dispatcher
        }
        if stilleSekunden >= basisZeit * pingSchwelleFaktor {
            return .ping
        }
        return .keine
    }

    /// Letzte Aktion innerhalb eines Einsatzes (neuester Zeitstempel).
    private func letzteAktionZeit(einsatz: Einsatz) -> Date? {
        var neueste: Date?

        for schritt in einsatz.schritteArray {
            for zuordnung in schritt.zuordnungenArray {
                let zeiten = [zuordnung.angenommenZeit, zuordnung.startZeit, zuordnung.endeZeit].compactMap { $0 }
                for z in zeiten {
                    if neueste == nil || z > neueste! {
                        neueste = z
                    }
                }
            }
        }

        // Fallback: Einsatz-Start
        if neueste == nil {
            neueste = einsatz.start
        }

        return neueste
    }

    // MARK: - Eskalation pruefen & loggen

    /// Prueft alle aktiven Einsaetze und eskaliert bei Bedarf.
    /// Sollte periodisch aufgerufen werden (z.B. alle 5 Min per Timer).
    func pruefeEskalationen() {
        let request: NSFetchRequest<Einsatz> = Einsatz.fetchRequest()
        request.predicate = NSPredicate(
            format: "statusRaw == %@ OR statusRaw == %@",
            EinsatzStatus.geplant.rawValue,
            EinsatzStatus.laeuft.rawValue
        )

        guard let einsaetze = try? context.fetch(request) else { return }

        for einsatz in einsaetze {
            let stufe = eskalationsstufe(einsatz: einsatz)
            let ampel = zeitAmpel(einsatz: einsatz)
            let uid = einsatz.id?.uuidString ?? "?"

            // Zeitueberschreitung → auto-eskalation
            if ampel == .rot && einsatz.status != .kritisch {
                einsatz.status = .kritisch
                einsatz.syncToTheBrain()

                brain.auditTrail?.log(
                    action: "EINSATZ_ZEIT_UEBERSCHRITTEN",
                    userId: "SYSTEM",
                    details: "Einsatz: \(einsatz.name ?? "?") hat Deadline ueberschritten",
                    actorType: "system",
                    objectType: "Einsatz",
                    objectId: uid,
                    result: "ESKALIERT"
                )
            }

            // Stille-Eskalation: nur loggen wenn noch nicht eskaliert auf dieser Stufe
            let bereitsEskaliert: String? = brain.get("^EINSATZ.\(uid).eskaliert")
            let aktuelleStufeRaw = String(stufe.rawValue)

            if stufe.rawValue > 0 && bereitsEskaliert != aktuelleStufeRaw {
                brain.set("^EINSATZ.\(uid).eskaliert", aktuelleStufeRaw)
                brain.set("^EINSATZ.\(uid).letzteAktion", Date().timeIntervalSince1970)

                let hatBlocker = einsatz.schritteArray.contains { $0.schrittStatus == .blockiert }
                let timestamp = ISO8601DateFormatter().string(from: Date())
                brain.set("^EINSATZ.\(uid).eskalation.\(timestamp).grund", "STILLE")
                brain.set("^EINSATZ.\(uid).eskalation.\(timestamp).stufe", stufe.rawValue)
                brain.set("^EINSATZ.\(uid).eskalation.\(timestamp).blocker", hatBlocker)

                brain.auditTrail?.log(
                    action: "EINSATZ_ESKALATION",
                    userId: "SYSTEM",
                    details: "Einsatz: \(einsatz.name ?? "?"), Stufe: \(stufe.rawValue), Blocker: \(hatBlocker)",
                    actorType: "system",
                    objectType: "Einsatz",
                    objectId: uid,
                    result: "ESKALIERT"
                )

                // Bei Stufe kritisch: Status setzen
                if stufe == .kritisch && einsatz.status != .kritisch {
                    einsatz.status = .kritisch
                    einsatz.syncToTheBrain()
                }
            }
        }

        try? context.save()
    }

    // MARK: - Eskalation zuruecksetzen

    /// Setzt die Eskalation zurueck wenn eine Aktion passiert.
    func eskalationZuruecksetzen(einsatz: Einsatz) {
        let uid = einsatz.id?.uuidString ?? "?"
        brain.set("^EINSATZ.\(uid).eskaliert", "0")
        brain.set("^EINSATZ.\(uid).letzteAktion", Date().timeIntervalSince1970)
    }
}
