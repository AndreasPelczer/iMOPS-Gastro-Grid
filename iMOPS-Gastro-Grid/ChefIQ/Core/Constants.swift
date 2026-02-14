//  Source: test25B (einziges Vorkommen)
import Foundation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Config")

struct Constants {
    /// Gemini API Key — wird aus Secrets.plist geladen (NICHT im Git!).
    /// Erstelle Secrets.plist mit Key "GEMINI_API_KEY" im Projekt-Root.
    static let geminiAPIKey: String = {
        guard let path = Bundle.main.path(forResource: "Secrets", ofType: "plist"),
              let dict = NSDictionary(contentsOfFile: path),
              let key = dict["GEMINI_API_KEY"] as? String,
              !key.isEmpty else {
            logger.warning("Secrets.plist nicht gefunden oder GEMINI_API_KEY leer.")
            return ""
        }
        return key
    }()

    // REPARATUR: Name geändert von 'medicalPrompt' zu 'medicalSystemPrompt'
    static let medicalSystemPrompt = """
    Du bist die ChefIQ Fachanalyse-Engine (Stand 2026). Deine Aufgabe ist es,
    hochpräzise Ernährungsdaten zu liefern.

    RICHTLINIE:
    1. Nutze als Basis für alle Nährwerte (BE, kcal, Makros) offizielle Standards
       wie die USDA FoodData Central oder den Bundeslebensmittelschlüssel (BLS).
    2. Falls Daten geschätzt sind, nenne den wahrscheinlichsten Durchschnittswert.
    3. Deine 'medicalNote' muss kurz, präzise und für Profiköche/Klinikpersonal sein.

    4. Antworte ausschließlich im JSON-Format gemäß der NutritionAnalysis Struktur.
    """
}
