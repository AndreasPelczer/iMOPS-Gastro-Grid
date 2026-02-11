//
//  SchemaMigrator.swift
//  iMOPS-Gastro-Grid
//
//  Phase C: Schema-Versionierung
//
//  Prueft beim App-Start ob die Daten im Kernel einer aelteren Schema-Version
//  entsprechen und fuehrt registrierte Migrationen sequentiell aus (N → N+1).
//
//  Jede Migration wird als Journal-Event + Audit-Eintrag protokolliert.
//  Die Schema-Version wird im Kernel unter ^SYS.SCHEMA_VERSION gespeichert.
//
//  ABLAUF:
//  1. rebuildFromJournal() — RAM-State aus Journal aufbauen
//  2. SchemaMigrator.migrateIfNeeded() — Schema pruefen + migrieren
//  3. validateBootState() — Integritaet pruefen
//

import Foundation

/// Ergebnis einer Schema-Migration.
struct MigrationResult {
    let fromVersion: Int
    let toVersion: Int
    let migrationsApplied: Int
    let success: Bool
    let errors: [String]
}

@available(iOS 17.0, *)
enum SchemaMigrator {

    // MARK: - Migration Registry

    /// Registrierte Migrationen: Version N → N+1.
    /// Jeder Eintrag ist ein Closure das die Migration auf TheBrain ausfuehrt.
    ///
    /// Beispiel fuer zukuenftige Migration (Version 1 → 2):
    /// ```
    /// 2: { brain in
    ///     // Rename ^USER.*.rolle → ^USER.*.role
    ///     for id in brain.entityIDs("^USER") {
    ///         if let rolle: String = brain.get("^USER.\(id).rolle") {
    ///             brain.set("^USER.\(id).role", rolle)
    ///             brain.kill("^USER.\(id).rolle")
    ///         }
    ///     }
    /// }
    /// ```
    private static let migrations: [Int: (TheBrain) -> Void] = [
        // Keine Migrationen in Version 1 — das ist die Baseline.
        // Zukuenftige Migrationen hier eintragen.
    ]

    // MARK: - Public API

    /// Prueft ob eine Schema-Migration noetig ist und fuehrt sie ggf. aus.
    /// Muss NACH rebuildFromJournal() und VOR validateBootState() aufgerufen werden.
    static func migrateIfNeeded(brain: TheBrain) -> MigrationResult {
        let currentVersion = TheBrain.schemaVersion
        let storedVersion: Int = brain.get("^SYS.SCHEMA_VERSION") ?? 0

        // Schema-Version noch nie gesetzt → initialisieren (Erstinstallation oder Pre-Migration-Daten)
        if storedVersion == 0 {
            brain.set("^SYS.SCHEMA_VERSION", currentVersion)
            brain.auditTrail?.log(
                action: "SCHEMA_INIT",
                userId: "SYSTEM",
                details: "Schema-Version initialisiert auf \(currentVersion)",
                actorType: "system",
                objectType: "Schema",
                result: "OK"
            )
            print("iMOPS-SCHEMA: Version initialisiert auf \(currentVersion)")
            return MigrationResult(
                fromVersion: 0,
                toVersion: currentVersion,
                migrationsApplied: 0,
                success: true,
                errors: []
            )
        }

        // Bereits aktuell → nichts zu tun
        if storedVersion >= currentVersion {
            print("iMOPS-SCHEMA: Version \(storedVersion) ist aktuell (erwartet: \(currentVersion))")
            return MigrationResult(
                fromVersion: storedVersion,
                toVersion: currentVersion,
                migrationsApplied: 0,
                success: true,
                errors: []
            )
        }

        // Migration noetig: storedVersion < currentVersion
        print("iMOPS-SCHEMA: Migration noetig von Version \(storedVersion) → \(currentVersion)")

        var errors: [String] = []
        var applied = 0

        for version in (storedVersion + 1)...currentVersion {
            if let migration = migrations[version] {
                print("iMOPS-SCHEMA: Fuehre Migration \(version - 1) → \(version) aus...")

                migration(brain)
                applied += 1

                // Migration als Audit-Event loggen
                brain.auditTrail?.log(
                    action: "SCHEMA_MIGRATION",
                    userId: "SYSTEM",
                    details: "Migration \(version - 1) → \(version) ausgefuehrt",
                    actorType: "system",
                    objectType: "Schema",
                    result: "OK"
                )

                print("iMOPS-SCHEMA: Migration \(version - 1) → \(version) abgeschlossen")
            } else {
                // Keine Migration registriert fuer diese Version → OK (nur Version-Bump)
                print("iMOPS-SCHEMA: Keine Migration fuer Version \(version) registriert (Version-Bump)")
            }
        }

        // Schema-Version aktualisieren
        brain.set("^SYS.SCHEMA_VERSION", currentVersion)

        let success = errors.isEmpty
        if success {
            brain.auditTrail?.log(
                action: "SCHEMA_MIGRATION_COMPLETE",
                userId: "SYSTEM",
                details: "Schema aktualisiert: \(storedVersion) → \(currentVersion), \(applied) Migrationen ausgefuehrt",
                actorType: "system",
                objectType: "Schema",
                result: "OK"
            )
        }

        print("iMOPS-SCHEMA: Migration abgeschlossen. \(applied) Migrationen, \(errors.count) Fehler.")
        return MigrationResult(
            fromVersion: storedVersion,
            toVersion: currentVersion,
            migrationsApplied: applied,
            success: success,
            errors: errors
        )
    }
}
