//
//  PapierFallbackGenerator.swift
//  iMOPS-Gastro-Grid
//
//  Phase D: Papier-Fallback PDF-Generator.
//  Erzeugt leere HACCP-Formulare als PDF fuer den Notfall
//  (iPad kaputt, Akku leer, Systemausfall).
//
//  Formulare:
//  - Temperaturprotokoll (leere Tabelle fuer 20 Messungen)
//  - Reinigungsprotokoll (leere Tabelle fuer 15 Eintraege)
//  - Wareneingang (leere Tabelle fuer 10 Lieferungen)
//  - Korrekturmassnahmen-Protokoll (leere Tabelle fuer 10 Eintraege)
//
//  Alle Formulare haben einen Kopfbereich zum handschriftlichen Ausfuellen
//  (Betriebsname, Datum, verantwortliche Person).
//

import UIKit
import Foundation

@available(iOS 17.0, *)
struct PapierFallbackGenerator {

    // MARK: - Result

    struct FallbackPDFResult {
        let data: Data
        let formCount: Int
        let success: Bool
    }

    // MARK: - Layout

    private static let pageWidth: CGFloat = 595.0
    private static let pageHeight: CGFloat = 842.0
    private static let margin: CGFloat = 50.0
    private static let contentWidth: CGFloat = 495.0
    private static let rowHeight: CGFloat = 22.0

    private static let titleFont = UIFont.boldSystemFont(ofSize: 16)
    private static let headerFont = UIFont.boldSystemFont(ofSize: 11)
    private static let labelFont = UIFont.systemFont(ofSize: 10)
    private static let smallFont = UIFont.systemFont(ofSize: 8)

    // MARK: - Generate All Forms

    static func generateAllForms(brain: TheBrain) -> FallbackPDFResult {
        let betrieb: String = brain.get("^BETRIEB.NAME") ?? "___________________________"

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight))
        var formCount = 0

        let data = renderer.pdfData { context in
            // Form 1: Temperaturprotokoll
            drawTemperaturForm(context: context, betrieb: betrieb)
            formCount += 1

            // Form 2: Reinigungsprotokoll
            drawReinigungForm(context: context, betrieb: betrieb)
            formCount += 1

            // Form 3: Wareneingang
            drawWareneingangForm(context: context, betrieb: betrieb)
            formCount += 1

            // Form 4: Korrekturmassnahmen
            drawKorrekturForm(context: context, betrieb: betrieb)
            formCount += 1
        }

        return FallbackPDFResult(data: data, formCount: formCount, success: true)
    }

    // MARK: - Shared Helpers

    private static func drawFormHeader(context: UIGraphicsPDFRendererContext, title: String, betrieb: String, subtitle: String) -> CGFloat {
        context.beginPage()
        var y: CGFloat = margin

        // Title
        let titleAttrs: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: UIColor.black]
        let titleSize = (title as NSString).size(withAttributes: titleAttrs)
        let titleX = (pageWidth - titleSize.width) / 2
        (title as NSString).draw(at: CGPoint(x: titleX, y: y), withAttributes: titleAttrs)
        y += titleSize.height + 4

        // Subtitle
        let subAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 9), .foregroundColor: UIColor.gray]
        let subSize = (subtitle as NSString).size(withAttributes: subAttrs)
        let subX = (pageWidth - subSize.width) / 2
        (subtitle as NSString).draw(at: CGPoint(x: subX, y: y), withAttributes: subAttrs)
        y += subSize.height + 16

        // Info fields
        let labelAttrs: [NSAttributedString.Key: Any] = [.font: labelFont, .foregroundColor: UIColor.black]
        let lineAttrs: [NSAttributedString.Key: Any] = [.font: labelFont, .foregroundColor: UIColor.lightGray]

        let fields = [
            ("Betrieb:", betrieb),
            ("Datum:", "____.____.________"),
            ("Verantwortlich:", "______________________________"),
        ]

        for (label, value) in fields {
            (label as NSString).draw(at: CGPoint(x: margin, y: y), withAttributes: labelAttrs)
            (value as NSString).draw(at: CGPoint(x: margin + 110, y: y), withAttributes: lineAttrs)
            y += 20
        }

        y += 12

        // Separator line
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: y))
        path.addLine(to: CGPoint(x: pageWidth - margin, y: y))
        UIColor.black.setStroke()
        path.lineWidth = 1.0
        path.stroke()
        y += 8

        return y
    }

    private static func drawTableHeader(columns: [(String, CGFloat)], y: inout CGFloat) {
        let attrs: [NSAttributedString.Key: Any] = [.font: headerFont, .foregroundColor: UIColor.black]
        var x = margin
        for (label, width) in columns {
            (label as NSString).draw(in: CGRect(x: x + 4, y: y + 3, width: width - 8, height: rowHeight), withAttributes: attrs)
            x += width
        }
        y += rowHeight

        // Header underline
        let path = UIBezierPath()
        path.move(to: CGPoint(x: margin, y: y))
        path.addLine(to: CGPoint(x: pageWidth - margin, y: y))
        UIColor.black.setStroke()
        path.lineWidth = 0.8
        path.stroke()
    }

    private static func drawEmptyRows(count: Int, columns: [(String, CGFloat)], y: inout CGFloat) {
        for i in 0..<count {
            // Row number
            let numAttrs: [NSAttributedString.Key: Any] = [.font: smallFont, .foregroundColor: UIColor.lightGray]
            ("\(i + 1)" as NSString).draw(at: CGPoint(x: margin - 16, y: y + 4), withAttributes: numAttrs)

            // Cell borders
            var x = margin
            for (_, width) in columns {
                let cellRect = CGRect(x: x, y: y, width: width, height: rowHeight)
                UIColor.lightGray.setStroke()
                let cellPath = UIBezierPath(rect: cellRect)
                cellPath.lineWidth = 0.3
                cellPath.stroke()
                x += width
            }
            y += rowHeight
        }
    }

    private static func drawFormFooter(y: CGFloat) {
        let footerY = pageHeight - margin + 5
        let attrs: [NSAttributedString.Key: Any] = [.font: smallFont, .foregroundColor: UIColor.gray]
        let text = "iMOPS Papier-Fallback — Bitte nach IT-Wiederherstellung in das System uebertragen."
        (text as NSString).draw(at: CGPoint(x: margin, y: footerY), withAttributes: attrs)

        let right = "Unterschrift: ________________________"
        let rightSize = (right as NSString).size(withAttributes: attrs)
        (right as NSString).draw(at: CGPoint(x: pageWidth - margin - rightSize.width, y: footerY), withAttributes: attrs)
    }

    // MARK: - Form 1: Temperaturprotokoll

    private static func drawTemperaturForm(context: UIGraphicsPDFRendererContext, betrieb: String) {
        var y = drawFormHeader(
            context: context,
            title: "Temperaturprotokoll",
            betrieb: betrieb,
            subtitle: "HACCP CCP-01 (Kerntemperatur) / CCP-02 (Kuehlung) — Papier-Fallback"
        )

        let columns: [(String, CGFloat)] = [
            ("Uhrzeit", 65),
            ("Ort / Geraet", 120),
            ("Typ", 55),
            ("Wert (C)", 60),
            ("Grenzwert", 65),
            ("OK?", 40),
            ("Massnahme", 90),
        ]

        drawTableHeader(columns: columns, y: &y)
        drawEmptyRows(count: 20, columns: columns, y: &y)
        drawFormFooter(y: y)
    }

    // MARK: - Form 2: Reinigungsprotokoll

    private static func drawReinigungForm(context: UIGraphicsPDFRendererContext, betrieb: String) {
        var y = drawFormHeader(
            context: context,
            title: "Reinigungs- und Desinfektionsprotokoll",
            betrieb: betrieb,
            subtitle: "4-Augen-Prinzip: Durchfuehrung + Kontrolle — Papier-Fallback"
        )

        let columns: [(String, CGFloat)] = [
            ("Uhrzeit", 60),
            ("Bereich", 120),
            ("Mittel", 80),
            ("Durchgef.", 80),
            ("Kontrolliert", 80),
            ("OK?", 40),
            ("Bemerkung", 35),
        ]

        drawTableHeader(columns: columns, y: &y)
        drawEmptyRows(count: 15, columns: columns, y: &y)
        drawFormFooter(y: y)
    }

    // MARK: - Form 3: Wareneingang

    private static func drawWareneingangForm(context: UIGraphicsPDFRendererContext, betrieb: String) {
        var y = drawFormHeader(
            context: context,
            title: "Wareneingangskontrolle",
            betrieb: betrieb,
            subtitle: "Lieferanten-Check, Temperatur, Sensorik — Papier-Fallback"
        )

        let columns: [(String, CGFloat)] = [
            ("Uhrzeit", 55),
            ("Lieferant", 100),
            ("Produkt", 100),
            ("Temp (C)", 55),
            ("Sensorik OK?", 70),
            ("Angenommen?", 70),
            ("Bemerkung", 45),
        ]

        drawTableHeader(columns: columns, y: &y)
        drawEmptyRows(count: 12, columns: columns, y: &y)
        drawFormFooter(y: y)
    }

    // MARK: - Form 4: Korrekturmassnahmen

    private static func drawKorrekturForm(context: UIGraphicsPDFRendererContext, betrieb: String) {
        var y = drawFormHeader(
            context: context,
            title: "Korrekturmassnahmen-Protokoll",
            betrieb: betrieb,
            subtitle: "Dokumentation bei Abweichungen (CCP-Verletzung, Reklamation) — Papier-Fallback"
        )

        let columns: [(String, CGFloat)] = [
            ("Datum/Zeit", 80),
            ("CCP / Bereich", 100),
            ("Abweichung", 110),
            ("Massnahme", 110),
            ("Verantw.", 95),
        ]

        drawTableHeader(columns: columns, y: &y)
        drawEmptyRows(count: 10, columns: columns, y: &y)
        drawFormFooter(y: y)
    }
}
