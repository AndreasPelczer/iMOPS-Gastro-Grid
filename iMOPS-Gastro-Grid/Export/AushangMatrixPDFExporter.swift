//
//  AushangMatrixPDFExporter.swift
//  iMOPS-Gastro-Grid
//
//  Die Menü-Matrix auf Papier (29.11.2026). A4 quer, weil 14 Spalten plus
//  Gerichtname im Hochformat unlesbar werden.
//
//  Diese Datei druckt nur. Welche Zeile ein Kreuz bekommt und welche
//  "in Prüfung" heisst, hat `AushangMatrixBauer` entschieden.
//
//  Zwei Dinge sind hier mit Absicht so und nicht anders:
//  — Die Legende wird aus `ZusatzstoffTabelle` gesetzt, nie von Hand
//    geschrieben. Sonst sagt die Legende irgendwann etwas anderes als
//    die Rechnung, und das merkt keiner.
//  — Eine Zeile "in Prüfung" bekommt keine Striche, sondern Text über die
//    ganze Breite. Ein Strich in einer Allergenspalte heisst "enthält nicht";
//    das darf er nur sagen, wenn es jemand geprüft hat.
//

import Foundation
#if canImport(UIKit)
import UIKit

enum AushangMatrixPDFExporter {

    private static let seite = CGSize(width: 841.8, height: 595.2)   // A4 quer
    private static let rand: CGFloat = 36

    private static let titel     = UIFont.boldSystemFont(ofSize: 18)
    private static let abschnitt = UIFont.boldSystemFont(ofSize: 11)
    private static let gericht   = UIFont.boldSystemFont(ofSize: 10)
    private static let beilage   = UIFont.systemFont(ofSize: 8)
    private static let normal    = UIFont.systemFont(ofSize: 9)
    private static let klein     = UIFont.systemFont(ofSize: 7.5)
    private static let kreuz     = UIFont.boldSystemFont(ofSize: 11)
    private static let kopfCode  = UIFont.boldSystemFont(ofSize: 10)

    private static let nrBreite: CGFloat = 28
    private static let nameBreite: CGFloat = 206
    private static let codeBreite: CGFloat = 30
    private static let zusatzBreite: CGFloat = 86

    static func erzeuge(_ matrix: AushangMatrix, freigabeVon: String, freigabeAm: String) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: seite))
        return renderer.pdfData { ctx in
            ctx.beginPage()
            var y: CGFloat = rand
            let tabellenBreite = nrBreite + nameBreite + codeBreite * 14 + zusatzBreite

            func text(_ s: String, _ font: UIFont, x: CGFloat, breite: CGFloat,
                      farbe: UIColor = .black, mittig: Bool = false) -> CGFloat {
                let stil = NSMutableParagraphStyle()
                stil.alignment = mittig ? .center : .natural
                stil.lineBreakMode = .byWordWrapping
                let attrs: [NSAttributedString.Key: Any] =
                    [.font: font, .foregroundColor: farbe, .paragraphStyle: stil]
                let hoehe = (s as NSString).boundingRect(
                    with: CGSize(width: breite, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attrs, context: nil).height
                (s as NSString).draw(in: CGRect(x: x, y: y, width: breite, height: hoehe),
                                     withAttributes: attrs)
                return hoehe
            }

            func linie(_ yy: CGFloat, stark: Bool = false) {
                let p = UIBezierPath()
                p.move(to: CGPoint(x: rand, y: yy))
                p.addLine(to: CGPoint(x: rand + tabellenBreite, y: yy))
                (stark ? UIColor.black : UIColor(white: 0.75, alpha: 1)).setStroke()
                p.lineWidth = stark ? 1.0 : 0.4
                p.stroke()
            }

            func neueSeiteWennNoetig(_ brauche: CGFloat) {
                if y + brauche > seite.height - rand { ctx.beginPage(); y = rand }
            }

            // ---- Kopf
            y += text("Allergene und Zusatzstoffe unserer Gerichte", titel,
                      x: rand, breite: tabellenBreite) + 2
            y += text("\(matrix.betrieb), \(matrix.anschrift) · Stand \(matrix.stand)",
                      klein, x: rand, breite: tabellenBreite, farbe: .darkGray) + 10

            // ---- Tabellenkopf
            linie(y, stark: true); y += 4
            var x = rand
            _ = text("Nr.", abschnitt, x: x, breite: nrBreite); x += nrBreite
            _ = text("Gericht", abschnitt, x: x, breite: nameBreite); x += nameBreite
            for (code, _) in matrix.legendeAllergene {
                _ = text(code, kopfCode, x: x, breite: codeBreite, mittig: true)
                x += codeBreite
            }
            _ = text("Zusatz", abschnitt, x: x, breite: zusatzBreite, mittig: true)
            y += 16
            linie(y, stark: true); y += 6

            // ---- Zeilen
            for zeile in matrix.zeilen {
                neueSeiteWennNoetig(34)
                let start = y
                var x = rand
                _ = text(zeile.nummer, normal, x: x, breite: nrBreite); x += nrBreite
                let namenHoehe = text(zeile.gericht, gericht, x: x, breite: nameBreite - 6)
                x += nameBreite

                var zeilenHoehe = max(namenHoehe, 12)

                if zeile.inPruefung {
                    // Keine Striche: ein Strich in einer Allergenspalte waere
                    // eine Aussage, und die hat hier niemand geprueft.
                    let restBreite = codeBreite * 14 + zusatzBreite
                    let h = text("in Prüfung — zu diesem Gericht liegt noch keine freigegebene "
                                 + "Angabe vor. Bitte das Küchenteam fragen.",
                                 beilage, x: x, breite: restBreite, farbe: UIColor(red: 0.70, green: 0.15, blue: 0.10, alpha: 1))
                    zeilenHoehe = max(zeilenHoehe, h)
                } else {
                    let yMitte = start + (zeilenHoehe - 12) / 2
                    let merker = y
                    y = yMitte
                    for (code, _) in matrix.legendeAllergene {
                        let drin = zeile.enthaelt(code)
                        _ = text(drin ? "✕" : "–", drin ? kreuz : normal, x: x, breite: codeBreite,
                                 farbe: drin ? .black : UIColor(white: 0.65, alpha: 1), mittig: true)
                        x += codeBreite
                    }
                    let nummern = zeile.zusatzNummern.map(String.init).joined(separator: ", ")
                    _ = text(nummern.isEmpty ? "–" : nummern, normal, x: x, breite: zusatzBreite,
                             farbe: nummern.isEmpty ? UIColor(white: 0.65, alpha: 1) : .black,
                             mittig: true)
                    y = merker

                    if !zeile.artFussnoten.isEmpty {
                        y = start + zeilenHoehe
                        let h = text(zeile.artFussnoten.joined(separator: " · "), beilage,
                                     x: rand + nrBreite, breite: nameBreite + 200, farbe: .darkGray)
                        zeilenHoehe += h + 1
                    }
                }

                y = start + zeilenHoehe + 7
                linie(y - 3)
            }

            // ---- Legenden
            y += 10
            neueSeiteWennNoetig(150)
            _ = text("Allergene — Anhang II LMIV", abschnitt, x: rand, breite: 360)
            _ = text("Zusatzstoffe — Kennzahlen dieses Aushangs", abschnitt,
                     x: rand + 390, breite: 330)
            y += 16

            let legendeStart = y
            var yLinks = y
            for (code, langtext) in matrix.legendeAllergene {
                y = yLinks
                _ = text("\(code)", UIFont.boldSystemFont(ofSize: 8), x: rand, breite: 14)
                let h = text(langtext, klein, x: rand + 16, breite: 344)
                yLinks += max(h, 10) + 1
            }

            var yRechts = legendeStart
            if matrix.legendeZusatz.isEmpty {
                y = yRechts
                yRechts += text("Auf diesem Aushang kommen keine kennzeichnungspflichtigen "
                                + "Zusatzstoffe vor.", klein, x: rand + 390, breite: 330,
                                farbe: .darkGray) + 2
            } else {
                for (nummer, klartext) in matrix.legendeZusatz {
                    y = yRechts
                    _ = text("\(nummer)", UIFont.boldSystemFont(ofSize: 8), x: rand + 390, breite: 16)
                    let h = text(klartext, klein, x: rand + 408, breite: 312)
                    yRechts += max(h, 10) + 1
                }
            }
            y = max(yLinks, yRechts) + 12

            // ---- Fuss
            neueSeiteWennNoetig(70)
            linie(y); y += 8
            y += text(AushangMatrixBauer.fusshinweis, klein, x: rand, breite: tabellenBreite,
                      farbe: .darkGray) + 10

            _ = text("Geprüft und freigegeben: \(freigabeVon), \(freigabeAm)", normal,
                     x: rand, breite: 400)
            _ = text("Erstellt mit iMOPS Gastro Grid — die vollständige Aufzeichnung je Gericht "
                     + "(§ 4 Abs. 4 Nr. 2 LMIDV) liegt als Einzelblatt vor.",
                     klein, x: rand + 410, breite: tabellenBreite - 410, farbe: .gray)
        }
    }

    static func dateiname(_ matrix: AushangMatrix) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return "Aushang-Matrix_\(df.string(from: Date())).pdf"
    }
}
#endif
