//
//  Allergen.swift
//  iMOPS-Gastro-Grid
//
//  EU-14 Allergene nach LMIV (VO EU Nr. 1169/2011)
//  Phase 4: Migration auf vollständige EU-14 Codes (A–N).
//
//  Ursprung: test25B (12 Codes: A,C,D,F,G,H,I,J,K,L,M,N,P,R)
//  Jetzt: EU-konform mit 14 Codes (A–N, lückenlos)
//  Neu hinzugekommen: B (Krebstiere), E (Erdnüsse)
//  Entfernt: P, R (waren nicht EU-14-konform)
//

import SwiftUI

enum Allergen: String, CaseIterable, Codable {
    case A = "A"    // Glutenhaltiges Getreide
    case B = "B"    // Krebstiere
    case C = "C"    // Eier
    case D = "D"    // Fisch
    case E = "E"    // Erdnüsse
    case F = "F"    // Soja
    case G = "G"    // Milch/Laktose
    case H = "H"    // Schalenfrüchte (8 Arten)
    case I = "I"    // Sellerie
    case J = "J"    // Senf
    case K = "K"    // Sesam
    case L = "L"    // Schwefeldioxid/Sulfite (>10mg/kg)
    case M = "M"    // Lupinen
    case N = "N"    // Weichtiere

    var name: String {
        switch self {
        case .A: return "Gluten"
        case .B: return "Krebstiere"
        case .C: return "Ei"
        case .D: return "Fisch"
        case .E: return "Erdnüsse"
        case .F: return "Soja"
        case .G: return "Milch/Laktose"
        case .H: return "Schalenfrüchte"
        case .I: return "Sellerie"
        case .J: return "Senf"
        case .K: return "Sesam"
        case .L: return "Sulfite"
        case .M: return "Lupine"
        case .N: return "Weichtiere"
        }
    }

    var icon: String {
        switch self {
        case .A: return "leaf.fill"
        case .B: return "allergens.fill"
        case .C: return "egg.fill"
        case .D: return "fish.fill"
        case .E: return "allergens.fill"
        case .G: return "drop.fill"
        case .L: return "ivfluid.bag.fill"
        default: return "exclamationmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .A, .G: return .orange
        case .B: return .red
        case .C: return .yellow
        case .D: return .blue
        case .E: return .brown
        default: return .secondary
        }
    }
}