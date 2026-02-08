//
//  KernelEskalationsService.swift
//  iMOPS-Gastro-Grid
//
//  Phase 8: Eskalation — Kernel-native Version
//  Arbeitet mit KernelEinsatz/KernelZuordnung statt CoreData.
//

import Foundation

@available(iOS 17.0, *)
struct KernelEskalationsService {

    private let brain = TheBrain.shared

    private let gelbSchwelle: Double = 0.80
    private let rotSchwelle: Double = 1.0
    private let stilleBasiszeitSekunden: TimeInterval = 4 * 60 * 60

    // MARK: - Ampel

    func zeitAmpel(zuordnung: KernelZuordnung, zeitvorgabeMinuten: Int) -> ZeitAmpel {
        guard zeitvorgabeMinuten > 0, let start = zuordnung.startZeit else { return .gruen }
        let anteil = Date().timeIntervalSince(start) / 60.0 / Double(zeitvorgabeMinuten)
        if anteil > rotSchwelle { return .rot }
        if anteil > gelbSchwelle { return .gelb }
        return .gruen
    }

    func zeitAmpel(einsatz: KernelEinsatz) -> ZeitAmpel {
        guard let start = einsatz.start, let ende = einsatz.ende else { return .gruen }
        let gesamt = ende.timeIntervalSince(start)
        guard gesamt > 0 else { return .gruen }
        let anteil = Date().timeIntervalSince(start) / gesamt
        if anteil > rotSchwelle { return .rot }
        if anteil > gelbSchwelle { return .gelb }
        return .gruen
    }

    func verbleibendeMinuten(einsatz: KernelEinsatz) -> Int? {
        guard let ende = einsatz.ende else { return nil }
        return max(0, Int(ende.timeIntervalSince(Date()) / 60.0))
    }

    func zeitFortschritt(einsatz: KernelEinsatz) -> Double? {
        guard let start = einsatz.start, let ende = einsatz.ende else { return nil }
        let gesamt = ende.timeIntervalSince(start)
        guard gesamt > 0 else { return nil }
        return Date().timeIntervalSince(start) / gesamt
    }

    // MARK: - Stille-Eskalation

    func berechneEskalationszeit(einsatz: KernelEinsatz) -> TimeInterval {
        let hatBlocker = einsatz.schritte.contains { $0.status == .blockiert }
        return hatBlocker ? stilleBasiszeitSekunden * 0.5 : stilleBasiszeitSekunden
    }

    func eskalationsstufe(einsatz: KernelEinsatz) -> Eskalationsstufe {
        guard let letzte = letzteAktionZeit(einsatz: einsatz) else { return .keine }
        let stilleSekunden = Date().timeIntervalSince(letzte)
        let basisZeit = berechneEskalationszeit(einsatz: einsatz)

        if stilleSekunden >= basisZeit * 2.0 { return .kritisch }
        if stilleSekunden >= basisZeit { return .dispatcher }
        if stilleSekunden >= basisZeit * 0.5 { return .ping }
        return .keine
    }

    private func letzteAktionZeit(einsatz: KernelEinsatz) -> Date? {
        var neueste: Date?
        for schritt in einsatz.schritte {
            for z in schritt.zuordnungen {
                for zeit in [z.angenommenZeit, z.startZeit, z.endeZeit].compactMap({ $0 }) {
                    if neueste == nil || zeit > neueste! { neueste = zeit }
                }
            }
        }
        return neueste ?? einsatz.start
    }
}
