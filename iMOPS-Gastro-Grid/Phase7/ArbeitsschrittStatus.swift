//
//  ArbeitsschrittStatus.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.4: Statusmodell fuer Arbeitsschritte
//
//  Offen -> Angenommen -> In Arbeit -> Erledigt/Blockiert
//  Angenommen wird AUTO gesetzt (kein Extra-Tap fuer Profis).
//

import SwiftUI

// MARK: - ArbeitsschrittStatus

/// Status eines Arbeitsschritts in der Ausfuehrungskette.
enum ArbeitsschrittStatus: String, CaseIterable, Codable, Identifiable {
    case offen = "offen"
    case angenommen = "angenommen"
    case inArbeit = "in_arbeit"
    case erledigt = "erledigt"
    case blockiert = "blockiert"
    case abgenommen = "abgenommen"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .offen: return "Offen"
        case .angenommen: return "Angenommen"
        case .inArbeit: return "In Arbeit"
        case .erledigt: return "Erledigt"
        case .blockiert: return "Blockiert"
        case .abgenommen: return "Abgenommen"
        }
    }

    var emoji: String {
        switch self {
        case .offen: return "\u{26AA}" // white circle
        case .angenommen: return "\u{1F535}" // blue circle
        case .inArbeit: return "\u{1F7E1}" // yellow circle
        case .erledigt: return "\u{1F7E2}" // green circle
        case .blockiert: return "\u{1F534}" // red circle
        case .abgenommen: return "\u{2705}" // checkmark
        }
    }

    var color: Color {
        switch self {
        case .offen: return .gray
        case .angenommen: return .blue
        case .inArbeit: return .yellow
        case .erledigt: return .green
        case .blockiert: return .red
        case .abgenommen: return .green
        }
    }

    var sfSymbol: String {
        switch self {
        case .offen: return "circle"
        case .angenommen: return "circle.inset.filled"
        case .inArbeit: return "play.circle.fill"
        case .erledigt: return "checkmark.circle.fill"
        case .blockiert: return "exclamationmark.circle.fill"
        case .abgenommen: return "checkmark.seal.fill"
        }
    }

    /// Prueft ob ein Uebergang in den Zielstatus erlaubt ist.
    func kannWechselnZu(_ ziel: ArbeitsschrittStatus) -> Bool {
        switch (self, ziel) {
        case (.offen, .angenommen): return true
        case (.offen, .inArbeit): return true      // Auto-Annahme ueberspringt
        case (.angenommen, .inArbeit): return true
        case (.inArbeit, .erledigt): return true
        case (.inArbeit, .blockiert): return true
        case (.blockiert, .inArbeit): return true   // Blocker geloest
        case (.erledigt, .abgenommen): return true  // Optionale Abnahme
        default: return false
        }
    }
}

// MARK: - BlockiertGrund

/// Pflicht-Auswahl wenn ein Schritt blockiert wird.
/// "Blockiert" ohne Grund ist nicht erlaubt.
enum BlockiertGrund: String, CaseIterable, Codable, Identifiable {
    case material = "MAT"       // Material fehlt
    case zugang = "ZUG"         // Kunde/Ort nicht zugaenglich
    case abhaengigkeit = "ABH"  // Abhaengigkeit zu anderem Schritt
    case unklarheit = "UNK"     // Unklarheit Anweisung
    case sonstiges = "SON"      // Sonstiges (+ Freitext)

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .material: return "Material fehlt"
        case .zugang: return "Ort nicht zugaenglich"
        case .abhaengigkeit: return "Abhaengigkeit"
        case .unklarheit: return "Anweisung unklar"
        case .sonstiges: return "Sonstiges"
        }
    }

    var sfSymbol: String {
        switch self {
        case .material: return "shippingbox"
        case .zugang: return "lock.fill"
        case .abhaengigkeit: return "arrow.triangle.branch"
        case .unklarheit: return "questionmark.circle"
        case .sonstiges: return "ellipsis.circle"
        }
    }

    /// Braucht dieser Grund zusaetzlichen Freitext?
    var brauchtFreitext: Bool {
        self == .sonstiges
    }
}

// MARK: - AnweisungsLevel

/// Detailgrad der Arbeitsanweisung.
/// System schlaegt vor, Dispatcher kann ueberschreiben.
enum AnweisungsLevel: String, CaseIterable, Codable, Identifiable {
    case einweisung = "einweisung"
    case ausbildung = "ausbildung"
    case profi = "profi"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .einweisung: return "Einweisung"
        case .ausbildung: return "Ausbildung"
        case .profi: return "Profi"
        }
    }

    var beschreibung: String {
        switch self {
        case .einweisung: return "Schritt-fuer-Schritt mit Fotos"
        case .ausbildung: return "Detailliert mit Checkliste"
        case .profi: return "Kurzform"
        }
    }
}
