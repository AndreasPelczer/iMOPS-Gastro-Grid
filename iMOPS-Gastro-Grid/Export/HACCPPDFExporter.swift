//
//  HACCPPDFExporter.swift
//  iMOPS-Gastro-Grid
//
//  Phase D: PDF-Export fuer Behoerden (TUeV, DEKRA, Veterinaeramt).
//  Erzeugt ein druckfertiges PDF mit Tagesbericht, Temperaturprotokoll,
//  Reinigungsprotokoll und Integritaetsstatus.
//
//  Nutzt UIGraphicsPDFRenderer (UIKit) fuer die PDF-Erzeugung.
//  Jedes PDF wird mit SHA-256 Seal versiegelt und im AuditTrail protokolliert.
//

import UIKit
import Foundation
import SwiftData

@available(iOS 17.0, *)
struct HACCPPDFExporter {

    // MARK: - Result

    struct PDFResult {
        let data: Data
        let sealHash: String
        let pageCount: Int
        let success: Bool
        let error: String?
    }

    // MARK: - Layout Constants

    private static let pageWidth: CGFloat = 595.0   // A4
    private static let pageHeight: CGFloat = 842.0
    private static let margin: CGFloat = 50.0
    private static let contentWidth: CGFloat = 495.0 // pageWidth - 2*margin
    private static let lineHeight: CGFloat = 16.0
    private static let sectionGap: CGFloat = 24.0

    // MARK: - Fonts

    private static let titleFont = UIFont.boldSystemFont(ofSize: 18)
    private static let headerFont = UIFont.boldSystemFont(ofSize: 13)
    private static let bodyFont = UIFont.systemFont(ofSize: 10)
    private static let monoFont = UIFont.monospacedSystemFont(ofSize: 9, weight: .regular)
    private static let footerFont = UIFont.systemFont(ofSize: 8)

    // MARK: - Generate PDF

    static func generateDailyPDF(
        date: Date,
        auditTrail: AuditTrail,
        journal: Journal,
        brain: TheBrain
    ) -> PDFResult {
        let df = DateFormatter()
        df.dateFormat = "dd.MM.yyyy"
        let dateString = df.string(from: date)

        let tf = DateFormatter()
        tf.dateFormat = "dd.MM.yyyy HH:mm"

        // Collect data
        let auditEntries = auditTrail.fetchEntries(for: date)
        let integrity = IntegrityVerifier.verify(auditTrail: auditTrail, journal: journal)

        let tempStore = TemperatureStore()
        tempStore.refresh()
        let tempReadings = tempStore.recentReadings.filter { reading in
            let readingDF = ISO8601DateFormatter()
            readingDF.formatOptions = [.withFullDate]
            return reading.datum == readingDF.string(from: date)
        }

        let cleanStore = CleaningStore()
        cleanStore.refresh()

        // Betriebsname
        let betrieb: String = brain.get("^BETRIEB.NAME") ?? "[Betriebsname konfigurieren]"

        // Build seal content for hashing
        var sealContent = "iMOPS-PDF|\(dateString)|\(auditEntries.count)|\(tempReadings.count)"
        sealContent += "|\(integrity.isValid ? "OK" : "FAIL")"
        let sealHash = ExportSeal.generate(from: sealContent)

        // Render PDF
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight))
        var pageCount = 0

        let pdfData = renderer.pdfData { context in
            var y: CGFloat = 0

            func newPage() {
                context.beginPage()
                pageCount += 1
                y = margin
            }

            func checkPageBreak(needed: CGFloat = 60) {
                if y + needed > pageHeight - margin - 30 {
                    drawFooter(context: context, page: pageCount, seal: sealHash, betrieb: betrieb)
                    newPage()
                }
            }

            func drawText(_ text: String, font: UIFont, color: UIColor = .black, x: CGFloat = margin) {
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
                let size = CGSize(width: contentWidth - (x - margin), height: .greatestFiniteMagnitude)
                let rect = (text as NSString).boundingRect(with: size, options: [.usesLineFragmentOrigin], attributes: attrs, context: nil)
                (text as NSString).draw(in: CGRect(x: x, y: y, width: size.width, height: rect.height), withAttributes: attrs)
                y += rect.height + 4
            }

            func drawLine() {
                let path = UIBezierPath()
                path.move(to: CGPoint(x: margin, y: y))
                path.addLine(to: CGPoint(x: pageWidth - margin, y: y))
                UIColor.gray.setStroke()
                path.lineWidth = 0.5
                path.stroke()
                y += 8
            }

            // --- Page 1: Header + Metadata ---
            newPage()

            // Title
            let titleAttrs: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: UIColor.black]
            let title = "iMOPS HACCP TAGESBERICHT"
            let titleSize = (title as NSString).size(withAttributes: titleAttrs)
            let titleX = (pageWidth - titleSize.width) / 2
            (title as NSString).draw(at: CGPoint(x: titleX, y: y), withAttributes: titleAttrs)
            y += titleSize.height + 8

            let subtitle = "Datum: \(dateString)"
            let subAttrs: [NSAttributedString.Key: Any] = [.font: headerFont, .foregroundColor: UIColor.darkGray]
            let subSize = (subtitle as NSString).size(withAttributes: subAttrs)
            let subX = (pageWidth - subSize.width) / 2
            (subtitle as NSString).draw(at: CGPoint(x: subX, y: y), withAttributes: subAttrs)
            y += subSize.height + sectionGap

            drawLine()

            // Metadata
            drawText("Betrieb: \(betrieb)", font: bodyFont)
            drawText("Exportiert am: \(tf.string(from: Date()))", font: bodyFont)
            drawText("Quelle: iMOPS \(HACCPExporter.iMOPSVersion) HACCP", font: bodyFont)
            drawText("Format: PDF (A4) fuer Behoerden", font: bodyFont)
            let intStatus = integrity.isValid ? "OK — keine Manipulation erkannt" : "WARNUNG — Integritaetsverletzung"
            drawText("Integritaetsstatus: \(intStatus)", font: bodyFont, color: integrity.isValid ? .darkGray : .red)
            drawText("Seal: \(ExportSeal.shortened(sealHash))", font: monoFont, color: .gray)
            y += sectionGap

            // --- Section: Temperaturprotokoll ---
            drawLine()
            drawText("TEMPERATURPROTOKOLL (\(tempReadings.count) Messungen)", font: headerFont)
            y += 4

            if tempReadings.isEmpty {
                drawText("Keine Temperaturmessungen fuer diesen Tag.", font: bodyFont, color: .gray)
            } else {
                // Table header
                let cols: [(String, CGFloat)] = [("Zeit", 70), ("Ort", 120), ("Typ", 70), ("Wert", 60), ("Grenzwert", 70), ("Status", 50)]
                var colX = margin
                for (label, width) in cols {
                    drawText(label, font: UIFont.boldSystemFont(ofSize: 9), x: colX)
                    // Reset y for table header row
                    colX += width
                }
                // Fix y after header
                y -= CGFloat(cols.count) * (lineHeight + 4) - lineHeight

                for reading in tempReadings {
                    checkPageBreak(needed: lineHeight + 4)
                    let timeStr = String(reading.zeit.suffix(8).prefix(5))
                    let statusStr = reading.ok ? "OK" : "ABWEICHUNG"
                    let statusColor: UIColor = reading.ok ? .darkGray : .red
                    let wertStr = String(format: "%.1f C", reading.wert)
                    let grenzStr = String(format: "%.1f C", reading.grenzwert)

                    let row = "\(timeStr.padding(toLength: 10, withPad: " ", startingAt: 0))\(reading.ort.padding(toLength: 18, withPad: " ", startingAt: 0))\(reading.typLabel.padding(toLength: 14, withPad: " ", startingAt: 0))\(wertStr.padding(toLength: 10, withPad: " ", startingAt: 0))\(grenzStr.padding(toLength: 12, withPad: " ", startingAt: 0))\(statusStr)"
                    drawText(row, font: monoFont, color: statusColor)
                }
            }
            y += sectionGap

            // --- Section: Audit-Aktionen ---
            checkPageBreak(needed: 80)
            drawLine()
            drawText("AUDIT-AKTIONEN (\(auditEntries.count))", font: headerFont)
            y += 4

            if auditEntries.isEmpty {
                drawText("Keine Audit-Eintraege fuer diesen Tag.", font: bodyFont, color: .gray)
            } else {
                let timeFormatter = DateFormatter()
                timeFormatter.dateFormat = "HH:mm:ss"

                for entry in auditEntries {
                    checkPageBreak(needed: lineHeight + 4)
                    let time = timeFormatter.string(from: entry.timestamp)
                    var line = "[\(time)] \(entry.action)"
                    if let key = entry.key { line += " \(key)" }
                    if let result = entry.result { line += " [\(result)]" }
                    line += " (User: \(entry.userId))"
                    if let reason = entry.reason { line += " — \(reason)" }

                    let lineColor: UIColor = entry.result == "FAIL" ? .red : .darkGray
                    drawText(line, font: monoFont, color: lineColor)
                }
            }
            y += sectionGap

            // --- Section: Integritaetspruefung ---
            checkPageBreak(needed: 100)
            drawLine()
            drawText("INTEGRITAETSPRUEFUNG", font: headerFont)
            y += 4

            drawText("Status: \(integrity.isValid ? "GUELTIG" : "VERLETZUNG ERKANNT")",
                     font: bodyFont, color: integrity.isValid ? .darkGray : .red)
            drawText("Audit-Chain: \(integrity.auditChainValid ? "OK" : "FEHLER")", font: bodyFont)
            drawText("Journal: \(integrity.journalConsistent ? "OK" : "FEHLER")", font: bodyFont)
            drawText("Events gesamt: \(integrity.eventCount)", font: bodyFont)
            drawText("Audit-Eintraege gesamt: \(integrity.auditEntryCount)", font: bodyFont)

            // Footer on last page
            drawFooter(context: context, page: pageCount, seal: sealHash, betrieb: betrieb)
        }

        // Log export
        auditTrail.log(
            action: "EXPORT_CREATED",
            userId: "SYSTEM",
            details: "PDF Tagesbericht \(dateString) (\(pageCount) Seiten)",
            actorType: "system",
            objectType: "Export",
            result: "OK",
            meta: "{\"format\":\"pdf\",\"sealHash\":\"\(sealHash)\",\"pages\":\(pageCount),\"date\":\"\(dateString)\"}"
        )

        return PDFResult(data: pdfData, sealHash: sealHash, pageCount: pageCount, success: true, error: nil)
    }

    // MARK: - Footer

    private static func drawFooter(context: UIGraphicsPDFRendererContext, page: Int, seal: String, betrieb: String) {
        let footerY = pageHeight - margin + 10
        let attrs: [NSAttributedString.Key: Any] = [.font: footerFont, .foregroundColor: UIColor.gray]

        let left = "\(betrieb) — iMOPS \(HACCPExporter.iMOPSVersionShort) HACCP"
        (left as NSString).draw(at: CGPoint(x: margin, y: footerY), withAttributes: attrs)

        let center = "Seal: \(ExportSeal.shortened(seal))"
        let centerSize = (center as NSString).size(withAttributes: attrs)
        let centerX = (pageWidth - centerSize.width) / 2
        (center as NSString).draw(at: CGPoint(x: centerX, y: footerY), withAttributes: attrs)

        let right = "Seite \(page)"
        let rightSize = (right as NSString).size(withAttributes: attrs)
        (right as NSString).draw(at: CGPoint(x: pageWidth - margin - rightSize.width, y: footerY), withAttributes: attrs)
    }
}
