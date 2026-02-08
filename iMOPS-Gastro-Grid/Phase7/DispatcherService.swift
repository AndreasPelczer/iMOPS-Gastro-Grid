//
//  DispatcherService.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7: Zentrale Logik fuer Dispatcher-Operationen.
//  Erstellt Einsaetze, Arbeitsschritte, weist MAs zu.
//
//  "iMOPS ist kein Planungstool, sondern ein Verantwortungs-Orchestrator."
//

import Foundation
import CoreData

@available(iOS 17.0, *)
struct DispatcherService {

    private let context: NSManagedObjectContext
    private let brain = TheBrain.shared

    init(context: NSManagedObjectContext) {
        self.context = context
    }

    // MARK: - Einsatz erstellen

    /// Erstellt einen neuen Einsatz innerhalb eines Events (Auftrag).
    @discardableResult
    func einsatzErstellen(
        event: Event,
        name: String,
        bereich: String? = nil,
        start: Date? = nil,
        ende: Date? = nil,
        verantwortlicher: Employee? = nil,
        dispatcherUserId: String
    ) -> Einsatz {
        let einsatz = Einsatz(context: context)
        einsatz.id = UUID()
        einsatz.name = name
        einsatz.bereich = bereich
        einsatz.start = start
        einsatz.ende = ende
        einsatz.statusRaw = EinsatzStatus.geplant.rawValue
        einsatz.verantwortlicherID = verantwortlicher?.id
        einsatz.event = event

        einsatz.syncToTheBrain()

        brain.auditTrail?.log(
            action: "EINSATZ_ERSTELLT",
            userId: dispatcherUserId,
            details: "Einsatz: \(name), Auftrag: \(event.title ?? event.name ?? "?")",
            actorType: "user",
            objectType: "Einsatz",
            objectId: einsatz.id?.uuidString,
            result: "OK"
        )

        return einsatz
    }

    // MARK: - Arbeitsschritt erstellen

    /// Erstellt einen neuen Arbeitsschritt innerhalb eines Einsatzes.
    @discardableResult
    func schrittErstellen(
        einsatz: Einsatz,
        bezeichnung: String,
        anweisung: String? = nil,
        zeitvorgabe: Int = 0,
        level: AnweisungsLevel = .profi,
        ablageort: String? = nil,
        dispatcherUserId: String
    ) -> Arbeitsschritt {
        let schritt = Arbeitsschritt(context: context)
        schritt.id = UUID()
        schritt.bezeichnung = bezeichnung
        schritt.anweisung = anweisung
        schritt.zeitvorgabe = Int16(zeitvorgabe)
        schritt.level = level
        schritt.ablageort = ablageort
        schritt.statusRaw = ArbeitsschrittStatus.offen.rawValue

        // Sort-Index: naechster freier Index
        let bisherige = einsatz.schritteArray
        schritt.sortIndex = Int16((bisherige.last?.sortIndex ?? -1) + 1)

        schritt.einsatz = einsatz

        schritt.syncToTheBrain()

        brain.auditTrail?.log(
            action: "SCHRITT_ERSTELLT",
            userId: dispatcherUserId,
            details: "Schritt: \(bezeichnung), Einsatz: \(einsatz.name ?? "?")",
            actorType: "user",
            objectType: "Arbeitsschritt",
            objectId: schritt.id?.uuidString,
            result: "OK"
        )

        return schritt
    }

    // MARK: - MA zuweisen

    /// Weist einen Mitarbeiter einem Arbeitsschritt zu.
    @discardableResult
    func mitarbeiterZuweisen(
        schritt: Arbeitsschritt,
        employee: Employee,
        dispatcherUserId: String
    ) -> Zuordnung {
        let zuordnung = Zuordnung(context: context)
        zuordnung.id = UUID()
        zuordnung.statusRaw = ArbeitsschrittStatus.offen.rawValue
        zuordnung.schritt = schritt
        zuordnung.employee = employee

        zuordnung.syncToTheBrain()

        brain.auditTrail?.log(
            action: "MA_ZUGEWIESEN",
            userId: dispatcherUserId,
            details: "MA: \(employee.name ?? "?") → Schritt: \(schritt.bezeichnung ?? "?")",
            actorType: "user",
            objectType: "Zuordnung",
            objectId: zuordnung.id?.uuidString,
            result: "OK"
        )

        return zuordnung
    }

    // MARK: - Verantwortlichen setzen

    /// Setzt den Verantwortlichen fuer einen Einsatz.
    /// Ein Einsatz hat immer genau einen Verantwortlichen.
    func verantwortlichenSetzen(
        einsatz: Einsatz,
        employee: Employee,
        dispatcherUserId: String
    ) {
        let bisheriger = einsatz.verantwortlicherID
        einsatz.verantwortlicherID = employee.id

        let uid = einsatz.id?.uuidString ?? "?"
        brain.set("^EINSATZ.\(uid).verantwortlicher", employee.id?.uuidString ?? "")

        brain.auditTrail?.log(
            action: "VERANTWORTLICHER_GESETZT",
            userId: dispatcherUserId,
            details: "Einsatz: \(einsatz.name ?? "?"), Verantwortlicher: \(employee.name ?? "?"), Bisheriger: \(bisheriger?.uuidString ?? "keiner")",
            actorType: "user",
            objectType: "Einsatz",
            objectId: einsatz.id?.uuidString,
            result: "OK"
        )
    }

    // MARK: - Zuordnung entfernen

    /// Entfernt eine MA-Zuordnung (nur Dispatcher/Verantwortlicher).
    func zuordnungEntfernen(
        zuordnung: Zuordnung,
        dispatcherUserId: String
    ) {
        let maName = zuordnung.employee?.name ?? "?"
        let schrittName = zuordnung.schritt?.bezeichnung ?? "?"

        // TheBrain aufraemen
        if let schrittId = zuordnung.schritt?.id?.uuidString,
           let empId = zuordnung.employee?.id?.uuidString {
            brain.killTree(prefix: "^ZUORDNUNG.\(schrittId).\(empId)")
        }

        context.delete(zuordnung)

        brain.auditTrail?.log(
            action: "ZUORDNUNG_ENTFERNT",
            userId: dispatcherUserId,
            details: "MA: \(maName) entfernt von Schritt: \(schrittName)",
            actorType: "user",
            objectType: "Zuordnung",
            result: "OK"
        )
    }

    // MARK: - Speichern

    /// Speichert alle Aenderungen im Context.
    func speichern() throws {
        guard context.hasChanges else { return }
        try context.save()
    }

    // MARK: - Queries

    /// Alle Einsaetze eines Events
    func einsaetze(fuer event: Event) -> [Einsatz] {
        let set = event.einsaetze as? Set<Einsatz> ?? []
        return set.sorted { ($0.start ?? .distantFuture) < ($1.start ?? .distantFuture) }
    }

    /// Alle Zuordnungen eines Mitarbeiters (heute)
    func zuordnungen(fuer employee: Employee) -> [Zuordnung] {
        let request: NSFetchRequest<Zuordnung> = Zuordnung.fetchRequest()
        request.predicate = NSPredicate(format: "employee == %@", employee)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Zuordnung.startZeit, ascending: true)]
        return (try? context.fetch(request)) ?? []
    }

    /// Alle offenen Blocker
    func offeneBlocker() -> [Zuordnung] {
        let request: NSFetchRequest<Zuordnung> = Zuordnung.fetchRequest()
        request.predicate = NSPredicate(format: "statusRaw == %@", ArbeitsschrittStatus.blockiert.rawValue)
        request.sortDescriptors = [NSSortDescriptor(keyPath: \Zuordnung.startZeit, ascending: false)]
        return (try? context.fetch(request)) ?? []
    }

    /// Anweisungs-Level vorschlagen basierend auf Erfahrung
    func levelVorschlagen(fuer employee: Employee) -> AnweisungsLevel {
        let erfahrung: Int = brain.get("^USER.\(employee.id?.uuidString ?? "").erfahrung") ?? 0
        switch erfahrung {
        case 0: return .einweisung
        case 1...5: return .ausbildung
        default: return .profi
        }
    }
}
