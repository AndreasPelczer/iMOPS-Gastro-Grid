//
//  KernelEntities.swift
//  iMOPS-Gastro-Grid
//
//  Phase 8: Kernel-native Entities
//
//  Reine Swift-Structs die direkt aus TheBrain gelesen werden.
//  Kein CoreData, kein NSManagedObject.
//  TheBrain ist Single Source of Truth.
//
//  Namespaces:
//  ^EINSATZ.{ID}.field     → KernelEinsatz
//  ^SCHRITT.{ID}.field     → KernelArbeitsschritt
//  ^ZUORDNUNG.{SCHRITT_ID}.{EMPLOYEE_ID}.field → KernelZuordnung
//

import Foundation

// MARK: - KernelEinsatz

@available(iOS 17.0, *)
struct KernelEinsatz: Identifiable {
    let id: String            // UUID-String
    var name: String
    var bereich: String?
    var start: Date?
    var ende: Date?
    var statusRaw: String
    var verantwortlicherID: String?
    var eventID: String?      // Referenz zum Event (Auftrag)

    var status: EinsatzStatus {
        EinsatzStatus(rawValue: statusRaw) ?? .geplant
    }

    /// Laedt einen Einsatz aus TheBrain
    static func load(id: String) -> KernelEinsatz? {
        let brain = TheBrain.shared
        let fields = brain.entityFields("^EINSATZ", id: id)
        guard let name = fields["name"] as? String else { return nil }

        return KernelEinsatz(
            id: id,
            name: name,
            bereich: fields["bereich"] as? String,
            start: (fields["start"] as? Double).map { Date(timeIntervalSince1970: $0) },
            ende: (fields["ende"] as? Double).map { Date(timeIntervalSince1970: $0) },
            statusRaw: fields["status"] as? String ?? "geplant",
            verantwortlicherID: fields["verantwortlicher"] as? String,
            eventID: fields["auftrag"] as? String
        )
    }

    /// Alle Einsaetze laden
    static func loadAll() -> [KernelEinsatz] {
        TheBrain.shared.entityIDs("^EINSATZ").compactMap { load(id: $0) }
    }

    /// Alle Einsaetze mit bestimmtem Status
    static func loadWhere(status: EinsatzStatus) -> [KernelEinsatz] {
        TheBrain.shared.findWhere("^EINSATZ", field: "status", equals: status.rawValue)
            .compactMap { load(id: $0) }
    }

    /// Alle Arbeitsschritte dieses Einsatzes
    var schritte: [KernelArbeitsschritt] {
        TheBrain.shared.findWhere("^SCHRITT", field: "einsatz", equals: id)
            .compactMap { KernelArbeitsschritt.load(id: $0) }
            .sorted { $0.sortIndex < $1.sortIndex }
    }

    /// Aggregierter Status berechnen
    func berechneStatus() -> EinsatzStatus {
        let schrittListe = schritte
        let schrittStatusListe = schrittListe.map { $0.status }
        let hatBlocker = schrittListe.contains { $0.status == .blockiert }
        return EinsatzStatus.berechne(aus: schrittStatusListe, hatBlocker: hatBlocker)
    }

    /// Speichert den Einsatz in TheBrain
    func save() {
        let brain = TheBrain.shared
        brain.set("^EINSATZ.\(id).name", name)
        brain.set("^EINSATZ.\(id).status", statusRaw)
        if let b = bereich { brain.set("^EINSATZ.\(id).bereich", b) }
        if let s = start { brain.set("^EINSATZ.\(id).start", s.timeIntervalSince1970) }
        if let e = ende { brain.set("^EINSATZ.\(id).ende", e.timeIntervalSince1970) }
        if let v = verantwortlicherID { brain.set("^EINSATZ.\(id).verantwortlicher", v) }
        if let ev = eventID { brain.set("^EINSATZ.\(id).auftrag", ev) }
    }

    /// Loescht den Einsatz und alle Kinder
    func delete() {
        // Erst Schritte loeschen (die loeschen ihre Zuordnungen)
        for schritt in schritte {
            schritt.delete()
        }
        TheBrain.shared.killTree(prefix: "^EINSATZ.\(id)")
    }
}

// MARK: - KernelArbeitsschritt

@available(iOS 17.0, *)
struct KernelArbeitsschritt: Identifiable {
    let id: String
    var bezeichnung: String
    var anweisung: String?
    var ablageort: String?
    var zeitvorgabe: Int       // Minuten
    var levelRaw: String
    var statusRaw: String
    var sortIndex: Int
    var einsatzID: String?

    var status: ArbeitsschrittStatus {
        ArbeitsschrittStatus(rawValue: statusRaw) ?? .offen
    }

    var level: AnweisungsLevel {
        AnweisungsLevel(rawValue: levelRaw) ?? .profi
    }

    /// Laedt einen Arbeitsschritt aus TheBrain
    static func load(id: String) -> KernelArbeitsschritt? {
        let fields = TheBrain.shared.entityFields("^SCHRITT", id: id)
        guard let bezeichnung = fields["bezeichnung"] as? String else { return nil }

        return KernelArbeitsschritt(
            id: id,
            bezeichnung: bezeichnung,
            anweisung: fields["anweisung"] as? String,
            ablageort: fields["ablageort"] as? String,
            zeitvorgabe: fields["zeitvorgabe"] as? Int ?? 0,
            levelRaw: fields["level"] as? String ?? "profi",
            statusRaw: fields["status"] as? String ?? "offen",
            sortIndex: fields["sortIndex"] as? Int ?? 0,
            einsatzID: fields["einsatz"] as? String
        )
    }

    /// Alle Zuordnungen dieses Schritts
    var zuordnungen: [KernelZuordnung] {
        KernelZuordnung.loadForSchritt(schrittID: id)
    }

    /// Aggregierter Status aus Zuordnungen
    func berechneAggregiertenStatus() -> ArbeitsschrittStatus {
        let liste = zuordnungen
        guard !liste.isEmpty else { return status }

        if liste.contains(where: { $0.status == .blockiert }) { return .blockiert }
        if liste.allSatisfy({ $0.status == .erledigt || $0.status == .abgenommen }) { return .erledigt }
        if liste.contains(where: { $0.status == .inArbeit }) { return .inArbeit }
        if liste.contains(where: { $0.status == .angenommen }) { return .angenommen }
        return .offen
    }

    /// Speichert in TheBrain
    func save() {
        let brain = TheBrain.shared
        brain.set("^SCHRITT.\(id).bezeichnung", bezeichnung)
        brain.set("^SCHRITT.\(id).status", statusRaw)
        brain.set("^SCHRITT.\(id).zeitvorgabe", zeitvorgabe)
        brain.set("^SCHRITT.\(id).level", levelRaw)
        brain.set("^SCHRITT.\(id).sortIndex", sortIndex)
        if let a = anweisung { brain.set("^SCHRITT.\(id).anweisung", a) }
        if let ab = ablageort { brain.set("^SCHRITT.\(id).ablageort", ab) }
        if let e = einsatzID { brain.set("^SCHRITT.\(id).einsatz", e) }
    }

    /// Loescht Schritt + alle Zuordnungen
    func delete() {
        for z in zuordnungen { z.delete() }
        TheBrain.shared.killTree(prefix: "^SCHRITT.\(id)")
    }
}

// MARK: - KernelZuordnung

@available(iOS 17.0, *)
struct KernelZuordnung: Identifiable {
    /// Composite-Key: SCHRITT_ID + EMPLOYEE_ID
    var id: String { "\(schrittID).\(employeeID)" }
    let schrittID: String
    let employeeID: String

    var statusRaw: String
    var startZeit: Date?
    var endeZeit: Date?
    var angenommenZeit: Date?
    var notiz: String?
    var nachweisFoto: String?
    var blockiertGrundRaw: String?
    var blockiertFreitext: String?

    var status: ArbeitsschrittStatus {
        ArbeitsschrittStatus(rawValue: statusRaw) ?? .offen
    }

    var blockiertGrund: BlockiertGrund? {
        guard let raw = blockiertGrundRaw else { return nil }
        return BlockiertGrund(rawValue: raw)
    }

    /// Dauer in Minuten
    var dauerMinuten: Int? {
        guard let s = startZeit, let e = endeZeit else { return nil }
        return Int(e.timeIntervalSince(s) / 60)
    }

    /// MA-Name aus TheBrain
    var employeeName: String {
        TheBrain.shared.get("^USER.\(employeeID).name") ?? "?"
    }

    // MARK: - Load

    /// Laedt eine einzelne Zuordnung
    static func load(schrittID: String, employeeID: String) -> KernelZuordnung? {
        let prefix = "^ZUORDNUNG.\(schrittID).\(employeeID)"
        let brain = TheBrain.shared
        guard let statusRaw: String = brain.get("\(prefix).status") else { return nil }

        return KernelZuordnung(
            schrittID: schrittID,
            employeeID: employeeID,
            statusRaw: statusRaw,
            startZeit: (brain.get("\(prefix).start") as Double?).map { Date(timeIntervalSince1970: $0) },
            endeZeit: (brain.get("\(prefix).ende") as Double?).map { Date(timeIntervalSince1970: $0) },
            angenommenZeit: (brain.get("\(prefix).angenommen") as Double?).map { Date(timeIntervalSince1970: $0) },
            notiz: brain.get("\(prefix).notiz"),
            nachweisFoto: brain.get("\(prefix).nachweisFoto"),
            blockiertGrundRaw: brain.get("\(prefix).blockiertGrund"),
            blockiertFreitext: brain.get("\(prefix).blockiertFreitext")
        )
    }

    /// Alle Zuordnungen fuer einen Schritt
    static func loadForSchritt(schrittID: String) -> [KernelZuordnung] {
        let brain = TheBrain.shared
        let prefix = "^ZUORDNUNG.\(schrittID)."
        let allKeys = brain.keys(prefix: prefix)

        // Extrahiere unique Employee-IDs (dritte Segment)
        var empIDs = Set<String>()
        for key in allKeys {
            let parts = key.components(separatedBy: ".")
            // ^ZUORDNUNG.schrittID.empID.field → parts[2] = empID
            if parts.count >= 4 {
                empIDs.insert(parts[2])
            }
        }

        return empIDs.compactMap { load(schrittID: schrittID, employeeID: $0) }
    }

    /// Alle Zuordnungen fuer einen Mitarbeiter
    static func loadForEmployee(employeeID: String) -> [KernelZuordnung] {
        let brain = TheBrain.shared
        let allKeys = brain.keys(prefix: "^ZUORDNUNG.")

        // Finde alle Schritt-IDs die diesen Employee haben
        var results: [KernelZuordnung] = []
        var seen = Set<String>()

        for key in allKeys {
            let parts = key.components(separatedBy: ".")
            // ^ZUORDNUNG.schrittID.empID.field
            guard parts.count >= 4, parts[2] == employeeID else { continue }
            let schrittID = parts[1]
            let compositeKey = "\(schrittID).\(employeeID)"
            guard !seen.contains(compositeKey) else { continue }
            seen.insert(compositeKey)

            if let z = load(schrittID: schrittID, employeeID: employeeID) {
                results.append(z)
            }
        }
        return results
    }

    /// Alle blockierten Zuordnungen
    static func alleBlockierten() -> [KernelZuordnung] {
        let brain = TheBrain.shared
        let allKeys = brain.keys(prefix: "^ZUORDNUNG.")

        var results: [KernelZuordnung] = []
        var seen = Set<String>()

        for key in allKeys where key.hasSuffix(".status") {
            if let val: String = brain.get(key), val == "blockiert" {
                let parts = key.components(separatedBy: ".")
                guard parts.count >= 4 else { continue }
                let schrittID = parts[1]
                let empID = parts[2]
                let compositeKey = "\(schrittID).\(empID)"
                guard !seen.contains(compositeKey) else { continue }
                seen.insert(compositeKey)

                if let z = load(schrittID: schrittID, employeeID: empID) {
                    results.append(z)
                }
            }
        }
        return results
    }

    // MARK: - Save

    func save() {
        let brain = TheBrain.shared
        let p = "^ZUORDNUNG.\(schrittID).\(employeeID)"

        brain.set("\(p).status", statusRaw)
        if let az = angenommenZeit { brain.set("\(p).angenommen", az.timeIntervalSince1970) }
        if let sz = startZeit { brain.set("\(p).start", sz.timeIntervalSince1970) }
        if let ez = endeZeit { brain.set("\(p).ende", ez.timeIntervalSince1970) }
        if let n = notiz { brain.set("\(p).notiz", n) }
        if let f = nachweisFoto { brain.set("\(p).nachweisFoto", f) }
        if let bg = blockiertGrundRaw { brain.set("\(p).blockiertGrund", bg) }
        if let bf = blockiertFreitext { brain.set("\(p).blockiertFreitext", bf) }
    }

    /// Phase 9: Synchroner Save — wartet auf Journal-Persistierung.
    /// Fuer kritische Statuswechsel (starten, fertig, blockiert, blocker-loesen).
    func saveSync() {
        let brain = TheBrain.shared
        let p = "^ZUORDNUNG.\(schrittID).\(employeeID)"

        // Status ist das kritischste Feld — sync persistieren
        brain.setSync("\(p).status", statusRaw)
        if let az = angenommenZeit { brain.set("\(p).angenommen", az.timeIntervalSince1970) }
        if let sz = startZeit { brain.set("\(p).start", sz.timeIntervalSince1970) }
        if let ez = endeZeit { brain.set("\(p).ende", ez.timeIntervalSince1970) }
        if let n = notiz { brain.set("\(p).notiz", n) }
        if let f = nachweisFoto { brain.set("\(p).nachweisFoto", f) }
        if let bg = blockiertGrundRaw { brain.set("\(p).blockiertGrund", bg) }
        if let bf = blockiertFreitext { brain.set("\(p).blockiertFreitext", bf) }
    }

    func delete() {
        TheBrain.shared.killTree(prefix: "^ZUORDNUNG.\(schrittID).\(employeeID)")
    }

    // MARK: - Status-Aktionen

    /// Auto-Annahme
    mutating func autoAnnahme(userId: String) {
        guard angenommenZeit == nil else { return }
        angenommenZeit = Date()
        if status == .offen { statusRaw = ArbeitsschrittStatus.angenommen.rawValue }
        saveSync()

        TheBrain.shared.auditTrail?.log(
            action: "SCHRITT_ANGENOMMEN",
            userId: userId,
            details: "Zuordnung: \(schrittID).\(employeeID), Auto-Annahme",
            actorType: "user",
            result: "OK"
        )
    }

    /// Starten
    mutating func starten(userId: String) -> Bool {
        guard status.kannWechselnZu(.inArbeit) else { return false }
        autoAnnahme(userId: userId)
        statusRaw = ArbeitsschrittStatus.inArbeit.rawValue
        if startZeit == nil { startZeit = Date() }
        saveSync()

        TheBrain.shared.auditTrail?.log(
            action: "SCHRITT_GESTARTET", userId: userId,
            details: "Schritt: \(schrittID)", actorType: "user", result: "OK"
        )
        return true
    }

    /// Fertig melden
    mutating func fertigMelden(userId: String) -> Bool {
        guard status.kannWechselnZu(.erledigt) else { return false }
        statusRaw = ArbeitsschrittStatus.erledigt.rawValue
        endeZeit = Date()
        saveSync()

        TheBrain.shared.auditTrail?.log(
            action: "SCHRITT_ERLEDIGT", userId: userId,
            details: "Schritt: \(schrittID), Dauer: \(dauerMinuten ?? 0) Min",
            actorType: "user", result: "OK"
        )
        return true
    }

    /// Blockieren
    mutating func blockieren(userId: String, grund: BlockiertGrund, freitext: String? = nil) -> Bool {
        guard status.kannWechselnZu(.blockiert) else { return false }
        statusRaw = ArbeitsschrittStatus.blockiert.rawValue
        blockiertGrundRaw = grund.rawValue
        if grund.brauchtFreitext { blockiertFreitext = freitext }
        saveSync()

        TheBrain.shared.auditTrail?.log(
            action: "SCHRITT_BLOCKIERT", userId: userId,
            details: "Schritt: \(schrittID), Grund: \(grund.displayName)\(freitext.map { " - \($0)" } ?? "")",
            actorType: "user", result: "BLOCKED"
        )
        return true
    }

    /// Blocker loesen
    mutating func blockerLoesen(userId: String) -> Bool {
        guard status == .blockiert, status.kannWechselnZu(.inArbeit) else { return false }
        statusRaw = ArbeitsschrittStatus.inArbeit.rawValue
        blockiertGrundRaw = nil
        blockiertFreitext = nil
        saveSync()

        TheBrain.shared.auditTrail?.log(
            action: "BLOCKER_GELOEST", userId: userId,
            details: "Schritt: \(schrittID)", actorType: "user", result: "OK"
        )
        return true
    }
}
