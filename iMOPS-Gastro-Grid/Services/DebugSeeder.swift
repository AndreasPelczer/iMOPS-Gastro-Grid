//
//  DebugSeeder.swift
//  Source: test25B (einziges Vorkommen)
//

import Foundation
import CoreData

enum DebugSeeder {

    /// Reentrancy-Guard gegen schnelle Mehrfachaufrufe
    private static var isSeeding = false

    // MARK: - Auto-Seed (beim App-Start, nur einmal)

    static func seedIfNeeded(context: NSManagedObjectContext) {
        #if DEBUG

        guard !isSeeding else { return }
        isSeeding = true
        defer { isSeeding = false }

        let key = "didSeedDemoEvent_v2"
        if UserDefaults.standard.bool(forKey: key) { return }

        // Nur seeden, wenn noch keine Events existieren
        let req: NSFetchRequest<Event> = Event.fetchRequest()
        req.fetchLimit = 1
        let existing = (try? context.fetch(req)) ?? []
        if !existing.isEmpty {
            UserDefaults.standard.set(true, forKey: key)
            return
        }

        seedDemoData(context: context)
        UserDefaults.standard.set(true, forKey: key)

        #endif
    }

    // MARK: - On-Demand: Demodaten laden (Button in Settings)
    /// Kann jederzeit aufgerufen werden – z.B. nach einem Reset.
    /// Legt einen kompletten Kantine-Arbeitstag an mit 5 Aufträgen.
    /// Gibt die Anzahl der angelegten Aufträge zurück (0 bei Fehler).
    @discardableResult
    static func seedDemoData(context: NSManagedObjectContext) -> Int {
        guard !isSeeding else { return 0 }
        isSeeding = true
        defer { isSeeding = false }

        // MARK: - Event (Arbeitstag)
        let event = Event(context: context)
        event.name = "DEMO: Kantine Mittagessen"
        event.title = "Kantine Mittagessen"
        event.location = "Produktionsküche / Kantine"
        event.setupTime = Calendar.current.date(bySettingHour: 7, minute: 30, second: 0, of: Date())
        event.eventStartTime = Calendar.current.date(bySettingHour: 11, minute: 30, second: 0, of: Date())
        event.eventEndTime = Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: Date())
        event.timeStamp = Date()
        event.notes = """
        Mittagessen Kantine – ca. 120 Portionen

        Suppe: Tomatencremesuppe mit Basilikum
        Salatbüffet: Marktsalate, Dressings, Toppings
        Hauptgang: Schweineschnitzel, Pommes Frites, Erbsen & Möhren
        Dessert: Schokopudding
        """

        // ─────────────────────────────────────────────
        // MARK: Auftrag 1: Suppe
        // ─────────────────────────────────────────────
        let suppeJob = Auftrag(context: context)
        suppeJob.event = event
        suppeJob.processingDetails = "Produktion: Tomatencremesuppe"
        suppeJob.statusRawValue = "pending"
        suppeJob.storageNote = "GN 1/1 tief"
        suppeJob.deliveryTemperature = true

        var suppeExtras = AuftragExtrasPayload()
        suppeExtras.trainingMode = true
        suppeExtras.station = "Kantine – Suppenstation"
        suppeExtras.persons = 120
        suppeExtras.pinnedProductIDs = ["90043"]        // Tomatencremesuppe mit Basilikum
        suppeExtras.pinnedLexikonCodes = ["T-LEGIE"]    // Legieren
        suppeExtras.allergenSummary = ["G", "L"]
        suppeExtras.lineItems = [
            AuftragLineItem(title: "Tomatencremesuppe mit Basilikum", amount: "40", unit: "Liter", note: "Heiß servieren, mit Sahnehaube verfeinern")
        ]
        suppeExtras.checklist = [
            AuftragChecklistItem(title: "MEP: Kippkessel / Topf bereitstellen"),
            AuftragChecklistItem(title: "MEP: GN 1/1 tief + Deckel bereitstellen"),
            AuftragChecklistItem(title: "MEP: Sahne, frisches Basilikum bereitstellen"),
            AuftragChecklistItem(title: "SOP: Suppe erhitzen auf 85°C – nicht kochen"),
            AuftragChecklistItem(title: "SOP: Abschmecken, ggf. mit Sahne legieren [T-LEGIE]"),
            AuftragChecklistItem(title: "SOP: In GN umfüllen, Temperatur dokumentieren"),
            AuftragChecklistItem(title: "SOP: Allergene beschriften (G, L)")
        ]
        suppeJob.extras = suppeExtras.toJSONString()

        // ─────────────────────────────────────────────
        // MARK: Auftrag 2: Salatbüffet
        // ─────────────────────────────────────────────
        let salatJob = Auftrag(context: context)
        salatJob.event = event
        salatJob.processingDetails = "Salatbüffet aufbauen"
        salatJob.statusRawValue = "pending"
        salatJob.storageNote = "Kühlvitrine"
        salatJob.deliveryTemperature = false

        var salatExtras = AuftragExtrasPayload()
        salatExtras.trainingMode = true
        salatExtras.station = "Kantine – Salatbüffet"
        salatExtras.persons = 120
        salatExtras.pinnedProductIDs = ["90341", "90344", "90346"]  // Salatplatte, Vinaigrette, Toppings
        salatExtras.pinnedLexikonCodes = ["A-RING"]                  // Anrichtering
        salatExtras.lineItems = [
            AuftragLineItem(title: "Salatplatte / Frische bunte Marktsalate", amount: "3", unit: "GN 1/1", note: "Nach Rezeptur herstellen und anrichten"),
            AuftragLineItem(title: "Dressing Vinaigrette", amount: "5", unit: "Liter", note: "Klares Dressing"),
            AuftragLineItem(title: "Topping (Tomaten, Gurken, Paprika, Karotten)", amount: "2", unit: "GN 1/3", note: "Frisch schneiden")
        ]
        salatExtras.checklist = [
            AuftragChecklistItem(title: "MEP: Salatbüffet-Vitrine reinigen & kühlen"),
            AuftragChecklistItem(title: "MEP: GN-Behälter 1/1 + 1/3 bereitstellen"),
            AuftragChecklistItem(title: "MEP: Dressing-Karaffen + Besteck auslegen"),
            AuftragChecklistItem(title: "SOP: Salate waschen, schleudern, anrichten"),
            AuftragChecklistItem(title: "SOP: Toppings schneiden und portionieren"),
            AuftragChecklistItem(title: "SOP: Vinaigrette anrühren, abschmecken"),
            AuftragChecklistItem(title: "SOP: Allergene-Schilder aufstellen"),
            AuftragChecklistItem(title: "SOP: Nachschub während Ausgabe sicherstellen")
        ]
        salatJob.extras = salatExtras.toJSONString()

        // ─────────────────────────────────────────────
        // MARK: Auftrag 3: Hauptgang (Schnitzel + Pommes + Gemüse)
        // ─────────────────────────────────────────────
        let hauptJob = Auftrag(context: context)
        hauptJob.event = event
        hauptJob.processingDetails = "Produktion: Schnitzel, Pommes, Erbsen & Möhren"
        hauptJob.statusRawValue = "pending"
        hauptJob.storageNote = "Hordenwagen 15"
        hauptJob.deliveryTemperature = true

        var hauptExtras = AuftragExtrasPayload()
        hauptExtras.trainingMode = true
        hauptExtras.station = "Kantine – Hauptausgabe"
        hauptExtras.persons = 120
        hauptExtras.pinnedProductIDs = ["29605", "91881", "91882"]  // Schnitzel, Pommes, Erbsen & Möhren
        hauptExtras.pinnedLexikonCodes = ["T-SOUF", "T-BATTI", "T-FRIT"]  // Soufflieren, Plattieren, Frittieren
        hauptExtras.allergenSummary = ["A", "C", "G"]
        hauptExtras.lineItems = [
            AuftragLineItem(title: "Schweineschnitzel vorfrittiert (170g)", amount: "120", unit: "Stück", note: "Regenerieren im Ofen bei 180°C ca. 14 Min. bis KT 72°C"),
            AuftragLineItem(title: "Pommes Frites", amount: "30", unit: "kg", note: "Im Ofen bei 200°C ca. 18 Min. oder Frittieren [T-FRIT] bei 175°C"),
            AuftragLineItem(title: "Erbsen und Möhren (Buttergemüse)", amount: "15", unit: "kg", note: "In Butter schwenken, Salz + Prise Zucker")
        ]
        hauptExtras.checklist = [
            AuftragChecklistItem(title: "MEP: Kombidämpfer vorheizen 180°C"),
            AuftragChecklistItem(title: "MEP: Fritteuse vorheizen 175°C (falls Pommes frittiert)"),
            AuftragChecklistItem(title: "MEP: GN-Bleche 1/1 gelocht (Schnitzel) + ungelocht (Pommes/Gemüse)"),
            AuftragChecklistItem(title: "MEP: Hordenwagen 15 prüfen & vorheizen"),
            AuftragChecklistItem(title: "MEP: Butter, Salz, Zucker für Gemüse bereitstellen"),
            AuftragChecklistItem(title: "SOP: Schnitzel auf Bleche legen – nicht überlappen [T-SOUF]"),
            AuftragChecklistItem(title: "SOP: Schnitzel regenerieren bis KT 72°C"),
            AuftragChecklistItem(title: "SOP: Pommes goldbraun backen/frittieren [T-FRIT]"),
            AuftragChecklistItem(title: "SOP: Erbsen & Möhren in Butter schwenken – bissfest lassen"),
            AuftragChecklistItem(title: "SOP: Alles in Hordenwagen einhängen, Temperatur dokumentieren"),
            AuftragChecklistItem(title: "SOP: Allergene beschriften (A, C, G)")
        ]
        hauptJob.extras = hauptExtras.toJSONString()

        // ─────────────────────────────────────────────
        // MARK: Auftrag 4: Dessert (Schokopudding)
        // ─────────────────────────────────────────────
        let dessertJob = Auftrag(context: context)
        dessertJob.event = event
        dessertJob.processingDetails = "Produktion: Schokopudding"
        dessertJob.statusRawValue = "pending"
        dessertJob.storageNote = "Portionsbecher, gekühlt"
        dessertJob.deliveryTemperature = false

        var dessertExtras = AuftragExtrasPayload()
        dessertExtras.trainingMode = true
        dessertExtras.station = "Kantine – Dessertausgabe"
        dessertExtras.persons = 120
        dessertExtras.pinnedProductIDs = ["91762"]       // Schokopudding
        dessertExtras.pinnedLexikonCodes = ["T-BAIN"]    // Bain-Marie (Schokolade schmelzen)
        dessertExtras.allergenSummary = ["F", "G"]
        dessertExtras.lineItems = [
            AuftragLineItem(title: "Schokopudding", amount: "120", unit: "Portionen", note: "Nach Rezeptur herstellen und anrichten, kalt servieren")
        ]
        dessertExtras.checklist = [
            AuftragChecklistItem(title: "MEP: Portionsbecher / Dessertschalen bereitstellen"),
            AuftragChecklistItem(title: "MEP: Sahne zum Garnieren vorbereiten"),
            AuftragChecklistItem(title: "SOP: Pudding nach Rezeptur herstellen"),
            AuftragChecklistItem(title: "SOP: In Portionsbecher abfüllen"),
            AuftragChecklistItem(title: "SOP: Kühlen bis Ausgabe (mind. 2 Std.)"),
            AuftragChecklistItem(title: "SOP: Allergene beschriften (F, G)")
        ]
        dessertJob.extras = dessertExtras.toJSONString()

        // ─────────────────────────────────────────────
        // MARK: Auftrag 5: Essensausgabe
        // ─────────────────────────────────────────────
        let ausgabeJob = Auftrag(context: context)
        ausgabeJob.event = event
        ausgabeJob.processingDetails = "VA: Essensausgabe Kantine 11:30–14:00 Uhr"
        ausgabeJob.statusRawValue = "pending"
        ausgabeJob.storageNote = ""
        ausgabeJob.deliveryTemperature = true

        var ausgabeExtras = AuftragExtrasPayload()
        ausgabeExtras.trainingMode = true
        ausgabeExtras.station = "Kantine – Ausgabetheke"
        ausgabeExtras.persons = 120
        ausgabeExtras.checklist = [
            AuftragChecklistItem(title: "MEP: Ausgabe-Station aufbauen & Beschilderung prüfen"),
            AuftragChecklistItem(title: "MEP: Allergene-Übersicht aushängen (A, C, F, G, L)"),
            AuftragChecklistItem(title: "SOP: Suppe aus Produktion übernehmen – Temperatur prüfen"),
            AuftragChecklistItem(title: "SOP: Schnitzel, Pommes, Gemüse aus Hordenwagen übernehmen"),
            AuftragChecklistItem(title: "SOP: Salatbüffet-Status prüfen"),
            AuftragChecklistItem(title: "SOP: Dessert aus Kühlung holen – rechtzeitig aufstellen"),
            AuftragChecklistItem(title: "SOP: Nachschub-Status beobachten, ggf. Nachproduktion"),
            AuftragChecklistItem(title: "SOP: Ausgabe beenden – Reste dokumentieren & Reinigung")
        ]
        ausgabeJob.extras = ausgabeExtras.toJSONString()

        // MARK: Speichern
        do {
            try context.save()
            print("✅ DemoSeeder: Kantine-Arbeitstag mit 5 Aufträgen angelegt.")
            return 5
        } catch {
            print("❌ DemoSeeder Fehler: \(error)")
            return 0
        }
    }
}
