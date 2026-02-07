//
//  SOPDocument.swift
//  iMOPS-Gastro-Grid
//
//  Phase 3: SOP Dokumentenlenkung mit linkedRules.
//  Versionierte Standard Operating Procedures mit Lifecycle.
//
//  Ersetzt die bisherige Enum-basierte AuftragTemplate NICHT,
//  sondern ergänzt sie als versionierbare, persistierte Referenz.
//
//  Je SOP gibt es genau eine aktive Version.
//  Ältere Versionen werden archiviert, bleiben aber für Rückverfolgung erhalten.
//

import Foundation
import SwiftData

/// A versioned Standard Operating Procedure document.
@available(iOS 17.0, *)
@Model
class SOPDocument {
    var id: UUID
    var sopId: String               // z.B. "SOP-TEMP-01" (stabil über Versionen)
    var title: String               // z.B. "Temperaturkontrolle Kühlraum"
    var version: String             // z.B. "1.4" (SemVer oder einfach Major.Minor)
    var status: String              // "active" | "archived"
    var validFrom: Date
    var approvedBy: String?         // Wer hat die Version freigegeben
    var linkedRules: [String]?      // Verknüpfte HACCP-Regeln, z.B. ["HACCP-CCP-01", "HACCP-CCP-02"]
    var checksum: String?           // Optional: SHA-256 über den Inhalt (für spätere Verifikation)
    var createdAt: Date

    init(id: UUID = UUID(),
         sopId: String,
         title: String,
         version: String,
         status: String = "active",
         validFrom: Date = Date(),
         approvedBy: String? = nil,
         linkedRules: [String]? = nil,
         checksum: String? = nil) {
        self.id = id
        self.sopId = sopId
        self.title = title
        self.version = version
        self.status = status
        self.validFrom = validFrom
        self.approvedBy = approvedBy
        self.linkedRules = linkedRules
        self.checksum = checksum
        self.createdAt = Date()
    }
}

// MARK: - SOP Registry

/// Registry for managing SOP documents via SwiftData.
/// Provides lookup, lifecycle management, and rule-based SOP resolution.
@available(iOS 17.0, *)
struct SOPRegistry {

    /// Fetch all SOPs from the given ModelContext.
    static func listSOPs(context: ModelContext) -> [SOPDocument] {
        let descriptor = FetchDescriptor<SOPDocument>(
            sortBy: [SortDescriptor(\.sopId), SortDescriptor(\.version)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Fetch all active SOPs.
    static func listActiveSOPs(context: ModelContext) -> [SOPDocument] {
        let predicate = #Predicate<SOPDocument> { doc in
            doc.status == "active"
        }
        let descriptor = FetchDescriptor<SOPDocument>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.sopId)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Fetch the active version of a specific SOP.
    static func getActiveSOP(sopId: String, context: ModelContext) -> SOPDocument? {
        let predicate = #Predicate<SOPDocument> { doc in
            doc.sopId == sopId && doc.status == "active"
        }
        var descriptor = FetchDescriptor<SOPDocument>(predicate: predicate)
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    /// Fetch a specific version of a SOP.
    static func getSOP(sopId: String, version: String, context: ModelContext) -> SOPDocument? {
        let predicate = #Predicate<SOPDocument> { doc in
            doc.sopId == sopId && doc.version == version
        }
        var descriptor = FetchDescriptor<SOPDocument>(predicate: predicate)
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    /// Fetch all versions of a SOP (newest first).
    static func getVersionHistory(sopId: String, context: ModelContext) -> [SOPDocument] {
        let predicate = #Predicate<SOPDocument> { doc in
            doc.sopId == sopId
        }
        let descriptor = FetchDescriptor<SOPDocument>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.validFrom, order: .reverse)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    /// Find the active SOP that covers a given HACCP rule ID.
    /// Searches the `linkedRules` array on all active SOPs.
    static func getSOPForRule(ruleId: String, context: ModelContext) -> SOPDocument? {
        let activeSOPs = listActiveSOPs(context: context)
        return activeSOPs.first { sop in
            sop.linkedRules?.contains(ruleId) ?? false
        }
    }

    /// Archive all active versions of a SOP (before activating a new one).
    static func archiveAllVersions(sopId: String, context: ModelContext) {
        let predicate = #Predicate<SOPDocument> { doc in
            doc.sopId == sopId && doc.status == "active"
        }
        let descriptor = FetchDescriptor<SOPDocument>(predicate: predicate)
        let active = (try? context.fetch(descriptor)) ?? []
        for doc in active {
            doc.status = "archived"
        }
    }

    /// Create and activate a new SOP version, archiving previous active versions.
    static func createNewVersion(
        sopId: String,
        title: String,
        version: String,
        approvedBy: String? = nil,
        linkedRules: [String]? = nil,
        validFrom: Date = Date(),
        context: ModelContext
    ) -> SOPDocument {
        archiveAllVersions(sopId: sopId, context: context)

        let doc = SOPDocument(
            sopId: sopId,
            title: title,
            version: version,
            status: "active",
            validFrom: validFrom,
            approvedBy: approvedBy,
            linkedRules: linkedRules
        )
        context.insert(doc)
        return doc
    }
}
