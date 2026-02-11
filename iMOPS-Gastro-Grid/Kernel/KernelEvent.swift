//
//  KernelEvent.swift
//  iMOPS-Gastro-Grid
//
//  Paket 1 Phase A+B: Kernel-native Event/Auftrag-Repraesentation.
//
//  Liest und schreibt Event-Daten aus/in TheBrain (^AUFTRAG.{id}.*).
//  Phase A: Nur Lese-Zugriff fuer KernelEinsatzErstellenSheet.
//  Phase B: Vollstaendige Properties + CRUD fuer alle Views.
//
//  Brain-Key-Schema:
//    ^AUFTRAG.{id}.titel          = String
//    ^AUFTRAG.{id}.kunde          = String
//    ^AUFTRAG.{id}.prioritaet     = String
//    ^AUFTRAG.{id}.deadline        = Double (timeIntervalSince1970)
//    ^AUFTRAG.{id}.nummer         = String (auftragNummer)
//    ^AUFTRAG.{id}.name           = String
//    ^AUFTRAG.{id}.notes          = String
//    ^AUFTRAG.{id}.location       = String
//    ^AUFTRAG.{id}.eventNumber    = String
//    ^AUFTRAG.{id}.setupTime      = Double (timeIntervalSince1970)
//    ^AUFTRAG.{id}.eventStartTime = Double (timeIntervalSince1970)
//    ^AUFTRAG.{id}.eventEndTime   = Double (timeIntervalSince1970)
//    ^AUFTRAG.{id}.timeStamp      = Double (timeIntervalSince1970)
//    ^AUFTRAG.{id}.extras         = String (JSON)
//

import Foundation

@available(iOS 17.0, *)
struct KernelEvent: Identifiable, Hashable {
    let id: String
    let titel: String
    let kunde: String
    let prioritaet: String
    let deadline: Date?
    let nummer: String?
    // Phase B: Erweiterte Properties
    let name: String?
    let notes: String?
    let location: String?
    let eventNumber: String?
    let setupTime: Date?
    let eventStartTime: Date?
    let eventEndTime: Date?
    let timeStamp: Date?
    let extras: String?

    // MARK: - Load from Brain

    static func load(id: String) -> KernelEvent? {
        let brain = TheBrain.shared
        let titel: String = brain.get("^AUFTRAG.\(id).titel") ?? ""
        let eventName: String? = brain.get("^AUFTRAG.\(id).name")

        // Mindestens titel oder name muss vorhanden sein
        guard !titel.isEmpty || (eventName != nil && !eventName!.isEmpty) else { return nil }

        let kunde: String = brain.get("^AUFTRAG.\(id).kunde") ?? ""
        let prioritaet: String = brain.get("^AUFTRAG.\(id).prioritaet") ?? "normal"
        let nummer: String? = brain.get("^AUFTRAG.\(id).nummer")
        let notes: String? = brain.get("^AUFTRAG.\(id).notes")
        let location: String? = brain.get("^AUFTRAG.\(id).location")
        let eventNumber: String? = brain.get("^AUFTRAG.\(id).eventNumber")
        let extras: String? = brain.get("^AUFTRAG.\(id).extras")

        return KernelEvent(
            id: id,
            titel: titel.isEmpty ? (eventName ?? "") : titel,
            kunde: kunde,
            prioritaet: prioritaet,
            deadline: loadDate(brain, "^AUFTRAG.\(id).deadline"),
            nummer: nummer,
            name: eventName,
            notes: notes,
            location: location,
            eventNumber: eventNumber ?? nummer,
            setupTime: loadDate(brain, "^AUFTRAG.\(id).setupTime"),
            eventStartTime: loadDate(brain, "^AUFTRAG.\(id).eventStartTime"),
            eventEndTime: loadDate(brain, "^AUFTRAG.\(id).eventEndTime"),
            timeStamp: loadDate(brain, "^AUFTRAG.\(id).timeStamp"),
            extras: extras
        )
    }

    private static func loadDate(_ brain: TheBrain, _ key: String) -> Date? {
        if let ts: Double = brain.get(key) {
            return Date(timeIntervalSince1970: ts)
        } else if let tsStr: String = brain.get(key),
                  let ts = Double(tsStr) {
            return Date(timeIntervalSince1970: ts)
        }
        return nil
    }

    /// Alle Events/Auftraege aus dem Brain (^AUFTRAG.*).
    static func loadAll() -> [KernelEvent] {
        let brain = TheBrain.shared
        let ids = brain.entityIDs("^AUFTRAG")
        return ids.compactMap { load(id: $0) }
            .sorted { ($0.eventStartTime ?? .distantFuture) < ($1.eventStartTime ?? .distantFuture) }
    }

    // MARK: - Create

    @discardableResult
    static func create(
        titel: String,
        notes: String = "",
        eventNumber: String = "",
        location: String = "",
        setupTime: Date? = nil,
        eventStartTime: Date? = nil,
        eventEndTime: Date? = nil
    ) -> KernelEvent {
        let brain = TheBrain.shared
        let id = UUID().uuidString

        brain.set("^AUFTRAG.\(id).titel", titel)
        brain.set("^AUFTRAG.\(id).name", titel)
        brain.set("^AUFTRAG.\(id).kunde", "")
        brain.set("^AUFTRAG.\(id).prioritaet", "normal")
        brain.set("^AUFTRAG.\(id).notes", notes)
        brain.set("^AUFTRAG.\(id).eventNumber", eventNumber)
        brain.set("^AUFTRAG.\(id).location", location)
        brain.set("^AUFTRAG.\(id).timeStamp", Date().timeIntervalSince1970)

        if let t = setupTime {
            brain.set("^AUFTRAG.\(id).setupTime", t.timeIntervalSince1970)
        }
        if let t = eventStartTime {
            brain.set("^AUFTRAG.\(id).eventStartTime", t.timeIntervalSince1970)
        }
        if let t = eventEndTime {
            brain.set("^AUFTRAG.\(id).eventEndTime", t.timeIntervalSince1970)
        }

        return KernelEvent(
            id: id,
            titel: titel,
            kunde: "",
            prioritaet: "normal",
            deadline: nil,
            nummer: nil,
            name: titel,
            notes: notes,
            location: location,
            eventNumber: eventNumber,
            setupTime: setupTime,
            eventStartTime: eventStartTime,
            eventEndTime: eventEndTime,
            timeStamp: Date(),
            extras: nil
        )
    }

    // MARK: - Update

    static func update(
        id: String,
        titel: String? = nil,
        notes: String? = nil,
        eventNumber: String? = nil,
        location: String? = nil,
        setupTime: Date? = nil,
        eventStartTime: Date? = nil,
        eventEndTime: Date? = nil
    ) {
        let brain = TheBrain.shared
        if let v = titel {
            brain.set("^AUFTRAG.\(id).titel", v)
            brain.set("^AUFTRAG.\(id).name", v)
        }
        if let v = notes { brain.set("^AUFTRAG.\(id).notes", v) }
        if let v = eventNumber { brain.set("^AUFTRAG.\(id).eventNumber", v) }
        if let v = location { brain.set("^AUFTRAG.\(id).location", v) }
        if let t = setupTime { brain.set("^AUFTRAG.\(id).setupTime", t.timeIntervalSince1970) }
        if let t = eventStartTime { brain.set("^AUFTRAG.\(id).eventStartTime", t.timeIntervalSince1970) }
        if let t = eventEndTime { brain.set("^AUFTRAG.\(id).eventEndTime", t.timeIntervalSince1970) }
    }

    // MARK: - Extras

    var extrasPayload: EventExtrasPayload {
        guard let s = extras, let data = s.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(EventExtrasPayload.self, from: data) else {
            return EventExtrasPayload()
        }
        return decoded
    }

    static func saveExtras(id: String, _ payload: EventExtrasPayload) {
        if let data = try? JSONEncoder().encode(payload),
           let json = String(data: data, encoding: .utf8) {
            TheBrain.shared.set("^AUFTRAG.\(id).extras", json)
        }
    }

    // MARK: - Delete

    static func delete(id: String) {
        TheBrain.shared.killTree(prefix: "^AUFTRAG.\(id)")
    }

    /// Kaskadierendes Loeschen: Event + alle zugehoerigen Einsaetze (→ Schritte → Zuordnungen)
    static func deleteWithCascade(id: String) {
        // Erst alle Einsaetze loeschen, die diesem Event zugeordnet sind
        let einsaetze = KernelEinsatz.loadAll().filter { $0.eventID == id }
        for einsatz in einsaetze {
            einsatz.delete() // Kaskadiert: Schritte → Zuordnungen
        }
        // Dann das Event selbst
        TheBrain.shared.killTree(prefix: "^AUFTRAG.\(id)")
    }

    // MARK: - Jobs (Auftraege)

    func loadJobs() -> [KernelAuftrag] {
        KernelAuftrag.loadForEvent(eventID: id)
    }

    func hasActiveJobs() -> Bool {
        loadJobs().contains { $0.status == .inProgress || $0.status == .pending || $0.status == .onHold }
    }

    // MARK: - Display

    var displayTitle: String {
        if !kunde.isEmpty {
            return "\(titel) — \(kunde)"
        }
        return titel
    }

    /// Titel fuer Views (wie Event.title)
    var title: String { titel }
}
