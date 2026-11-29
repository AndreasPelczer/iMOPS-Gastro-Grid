//
//  AushangPDFExporter.swift
//  iMOPS-Gastro-Grid
//
//  Das Blatt auf Papier (29.11.2026). Nach dem Muster von HACCPPDFExporter,
//  gleicher Ordner, gleiche Machart: UIGraphicsPDFRenderer, A4.
//
//  Diese Datei DRUCKT nur. Ob ueberhaupt gedruckt werden darf, hat
//  `AushangBauer` entschieden — hier kommt nur noch ein fertiges
//  `AushangBlatt` an. Deshalb gibt es hier keinen einzigen Zweig,
//  der eine Luecke uebergeht.
//
//  Hervorhebung der Allergene: Art. 21 Abs. 1 b LMIV. Im Druck heisst das
//  fett UND mit vorangestelltem Code, damit es auch in Schwarzweiss traegt.
//

import Foundation
#if canImport(UIKit)
import UIKit

enum AushangPDFExporter {

    private static let seite = CGSize(width: 595.2, height: 841.8)   // A4, 72 dpi
    private static let rand: CGFloat = 48

    private static let titel     = UIFont.boldSystemFont(ofSize: 20)
    private static let gericht   = UIFont.boldSystemFont(ofSize: 15)
    private static let abschnitt = UIFont.boldSystemFont(ofSize: 12)
    private static let gross     = UIFont.boldSystemFont(ofSize: 13)
    private static let normal    = UIFont.systemFont(ofSize: 11)
    private static let klein     = UIFont.systemFont(ofSize: 9)
    private static let mono      = UIFont.monospacedSystemFont(ofSize: 11, weight: .bold)

    static func erzeuge(_ blatt: AushangBlatt) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: seite))
        return renderer.pdfData { ctx in
            ctx.beginPage()
            var y: CGFloat = rand
            let breite = seite.width - 2 * rand

            func schreibe(_ text: String, _ font: UIFont,
                          farbe: UIColor = .black, x: CGFloat = rand, abstand: CGFloat = 4) {
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: farbe]
                let hoehe = (text as NSString).boundingRect(
                    with: CGSize(width: breite - (x - rand), height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attrs, context: nil).height
                if y + hoehe > seite.height - rand {
                    ctx.beginPage()
                    y = rand
                }
                (text as NSString).draw(in: CGRect(x: x, y: y, width: breite - (x - rand), height: hoehe),
                                        withAttributes: attrs)
                y += hoehe + abstand
            }

            func linie(stark: Bool = false) {
                let pfad = UIBezierPath()
                pfad.move(to: CGPoint(x: rand, y: y))
                pfad.addLine(to: CGPoint(x: seite.width - rand, y: y))
                (stark ? UIColor.black : UIColor.lightGray).setStroke()
                pfad.lineWidth = stark ? 1.2 : 0.5
                pfad.stroke()
                y += stark ? 12 : 8
            }

            // ---- Kopf
            schreibe("Allergene und Zusatzstoffe", titel, abstand: 2)
            schreibe("Aufzeichnung nach § 4 Abs. 4 Nr. 2 LMIDV", klein, farbe: .darkGray, abstand: 10)
            linie(stark: true)

            schreibe(blatt.kopf.gericht, gericht, abstand: 8)

            let kopfzeilen = [
                ("Betrieb", "\(blatt.kopf.betrieb), \(blatt.kopf.anschrift)"),
                ("Rezeptfassung", blatt.kopf.rezeptfassung),
                ("Stand", blatt.kopf.stand),
                ("Geprüft von", blatt.kopf.geprueftVon),
                ("Geprüft am", blatt.kopf.geprueftAm),
            ]
            // Bezeichnung und Wert stehen auf EINER Zeile: beides bei gleichem y
            // zeichnen, danach einmal vorruecken.
            for (bezeichnung, wert) in kopfzeilen {
                if y + 16 > seite.height - rand { ctx.beginPage(); y = rand }
                (("\(bezeichnung):") as NSString).draw(
                    at: CGPoint(x: rand, y: y + 1),
                    withAttributes: [.font: klein, .foregroundColor: UIColor.darkGray])
                (wert as NSString).draw(
                    at: CGPoint(x: rand + 92, y: y),
                    withAttributes: [.font: normal, .foregroundColor: UIColor.black])
                y += 16
            }
            y += 6
            linie()

            // ---- Allergene, hervorgehoben (Art. 21 Abs. 1 b LMIV)
            schreibe("Enthält", abschnitt, abstand: 6)
            if blatt.allergene.isEmpty {
                schreibe("keines der 14 kennzeichnungspflichtigen Allergene", gross, abstand: 6)
            } else {
                for a in blatt.allergene {
                    // Code und Wortlaut stehen nebeneinander: der Code wird ohne
                    // Vorruecken gesetzt, der Wortlaut nimmt die Zeilenhoehe.
                    if y + 18 > seite.height - rand { ctx.beginPage(); y = rand }
                    (a.code as NSString).draw(at: CGPoint(x: rand, y: y),
                                              withAttributes: [.font: mono,
                                                               .foregroundColor: UIColor.black])
                    schreibe(a.text, gross, x: rand + 26, abstand: 3)
                    if a.ausSchwefelung {
                        schreibe("aus der Schwefelung (Kennzahl 5)", klein, farbe: .darkGray,
                                 x: rand + 26, abstand: 3)
                    }
                }
            }
            y += 4
            linie()

            // ---- Zusatzstoffe im Klartext (§ 5 Abs. 1 LMZDV)
            schreibe("Zusatzstoffe", abschnitt, abstand: 6)
            if blatt.zusatzstoffe.isEmpty {
                schreibe("keine kennzeichnungspflichtigen Zusatzstoffe", normal, abstand: 6)
            } else {
                for z in blatt.zusatzstoffe { schreibe("• \(z)", normal, abstand: 3) }
            }
            for h in blatt.weitereHinweise {
                schreibe("• \(h) — nicht zugeordnet, von Hand prüfen", normal, farbe: .darkGray, abstand: 3)
            }
            y += 4
            linie()

            // ---- Zutatenverzeichnis
            schreibe("Verwendete Zutaten", abschnitt, abstand: 6)
            for z in blatt.zutaten {
                let menge = [z.menge, z.einheit].filter { !$0.isEmpty }.joined(separator: " ")
                let codes = z.codes.isEmpty ? "" : "   [\(z.codes.joined(separator: ", "))]"
                schreibe("\(z.name)\(menge.isEmpty ? "" : " — \(menge)")\(codes)", normal, abstand: 2)
            }
            y += 8
            linie()

            // ---- Fuss
            schreibe("Diese Aufzeichnung ist für die zuständige Behörde und auf Nachfrage für "
                     + "den Gast unmittelbar zugänglich zu halten (§ 4 Abs. 4 Nr. 2 LMIDV). "
                     + "Allergene sind nach Art. 21 Abs. 1 b LMIV hervorgehoben; Zusatzstoffe "
                     + "sind nach § 5 Abs. 1 LMZDV im Klartext angegeben.",
                     klein, farbe: .darkGray, abstand: 6)
            schreibe("Erstellt mit iMOPS Gastro Grid. Das Blatt entsteht nur, wenn jede Zutat "
                     + "einen belegten Stammsatz hat — eine Lücke sperrt den Aushang.",
                     klein, farbe: .gray)
        }
    }

    /// Dateiname ohne Sonderzeichen, mit Datum.
    static func dateiname(_ blatt: AushangBlatt) -> String {
        let sauber = blatt.kopf.gericht
            .folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE"))
            .replacingOccurrences(of: "[^A-Za-z0-9]+", with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return "Aushang_\(sauber.isEmpty ? "Gericht" : sauber)_\(df.string(from: Date())).pdf"
    }
}
#endif
