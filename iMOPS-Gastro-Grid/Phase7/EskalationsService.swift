//
//  EskalationsService.swift
//  iMOPS-Gastro-Grid
//
//  Phase 7.6: Zeitlimit & Eskalation — Shared Enums
//
//  Die CoreData-basierte EskalationsService-Klasse wurde durch
//  KernelEskalationsService ersetzt (Phase 8).
//  Dieses File behaelt nur die gemeinsam genutzten Enums.
//

import Foundation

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
