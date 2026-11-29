//
//  EtikettScanner.swift
//  iMOPS-Gastro-Grid
//
//  Foto vom Etikett -> Text -> Allergen-Vorschlaege (28.11.2026).
//  Alles auf dem Geraet, nichts verlaesst das Haus, kein Modell im Spiel.
//
//  Warum nicht OCRService.performOCR wiederverwenden: der setzt
//  `usesLanguageCorrection = true`. Fuer Fliesstext ist das richtig, fuer ein
//  Zutatenverzeichnis falsch — die Sprachkorrektur buegelt genau die
//  GROSSSCHREIBUNG und die Fachbegriffe glatt, die hier das Signal sind
//  (Art. 21 Abs. 1 b LMIV). Deshalb eine eigene, anders eingestellte Anfrage.
//

import Foundation
import Vision
import os

#if canImport(UIKit)
import UIKit
#endif

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Etikett")

enum EtikettScanner {

    enum Fehler: Error { case keinBild, keineTabelle, visionFehler(String) }

    /// Rohtext aus einem Etikettenfoto. Zeilen bleiben Zeilen.
    static func text(aus cgBild: CGImage, fertig: @escaping (Result<String, Fehler>) -> Void) {
        let anfrage = VNRecognizeTextRequest { anfrage, fehler in
            if let fehler { return fertig(.failure(.visionFehler(fehler.localizedDescription))) }
            let zeilen = (anfrage.results as? [VNRecognizedTextObservation] ?? [])
                .compactMap { $0.topCandidates(1).first?.string }
            fertig(.success(zeilen.joined(separator: "\n")))
        }
        anfrage.recognitionLevel = .accurate
        // KEINE Sprachkorrektur: sie wuerde "MAGERMILCHPULVER" glaetten.
        anfrage.usesLanguageCorrection = false
        anfrage.recognitionLanguages = ["de-DE", "en-US"]

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try VNImageRequestHandler(cgImage: cgBild, options: [:]).perform([anfrage])
            } catch {
                fertig(.failure(.visionFehler(error.localizedDescription)))
            }
        }
    }

    /// Der ganze Weg: Foto -> Text -> Vorschlaege.
    /// Das Ergebnis ist ein VORSCHLAG. Es wird nirgends gespeichert und
    /// niemals als Deklaration verwendet, bevor ein Mensch es bestaetigt hat.
    static func lies(cgBild: CGImage, bundle: Bundle = .main,
                     fertig: @escaping (Result<(text: String, befund: EtikettBefund), Fehler>) -> Void) {
        guard let tabelle = AllergenTabelle.laden(bundle: bundle) else {
            logger.error("Allergen_Begriffe.json nicht ladbar")
            return fertig(.failure(.keineTabelle))
        }
        text(aus: cgBild) { ergebnis in
            switch ergebnis {
            case .failure(let f): fertig(.failure(f))
            case .success(let roh):
                let befund = EtikettLeser.lies(roh, tabelle: tabelle)
                logger.info("Etikett gelesen: \(befund.codes.joined(separator: ","), privacy: .public)")
                fertig(.success((roh, befund)))
            }
        }
    }

    #if canImport(UIKit)
    static func lies(bild: UIImage, bundle: Bundle = .main,
                     fertig: @escaping (Result<(text: String, befund: EtikettBefund), Fehler>) -> Void) {
        guard let cg = bild.cgImage else { return fertig(.failure(.keinBild)) }
        lies(cgBild: cg, bundle: bundle, fertig: fertig)
    }
    #endif
}
