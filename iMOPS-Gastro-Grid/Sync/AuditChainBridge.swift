//
//  AuditChainBridge.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: Audit-Chain Brücke für mehrere Geräte.
//
//  Problem:
//  Die bestehende AuditTrail-Hash-Chain ist linear (ein Gerät).
//  Mit Multi-Device hat jedes Gerät seine eigene Chain.
//  Wir können nicht eine globale Chain über alle Geräte erzwingen
//  (offline Geräte können keinen previousHash vom anderen Gerät kennen).
//
//  Lösung: Device-lokale Chains + Cross-Device-Verification
//  - Jedes Gerät behält seine eigene lineare Hash-Chain (unverändert!)
//  - AuditChainBridge prüft die Konsistenz ZWISCHEN den Chains
//  - Bei Sync werden die Chain-Endpunkte (latest Hash pro Device) verglichen
//  - Ein "Merge-Hash" wird berechnet, der alle Device-Chains umfasst
//
//  ARCHITEKTUR-REGEL:
//  AuditTrail.swift wird NICHT verändert.
//  AuditChainBridge arbeitet nur lesend auf den bestehenden Audit-Entries.
//

import Foundation
import CryptoKit
import SwiftData

/// Zusammenfassung der Audit-Chain eines Geräts
struct DeviceChainDigest {
    /// Device-ID
    let deviceId: String
    /// Anzahl Audit-Einträge von diesem Gerät
    let entryCount: Int
    /// Letzter Hash in der Chain dieses Geräts
    let latestHash: String
    /// Zeitstempel des neuesten Eintrags
    let latestTimestamp: Date?
    /// Ist die lokale Chain dieses Geräts intakt?
    let isChainValid: Bool
}

/// Ergebnis einer Cross-Device-Verification
struct CrossDeviceVerification {
    /// Sind alle Device-Chains individuell valide?
    let allChainsValid: Bool
    /// Digest pro Gerät
    let deviceDigests: [DeviceChainDigest]
    /// Der Merge-Hash über alle Devices (deterministisch)
    let mergeHash: String
    /// Gesamtzahl der Audit-Einträge
    let totalEntries: Int
    /// Anzahl beteiligter Geräte
    let deviceCount: Int
}

/// Audit-Chain Brücke für Multi-Device-Verification.
/// Arbeitet nur lesend auf bestehenden AuditLogEntry-Daten.
@available(iOS 17.0, *)
enum AuditChainBridge {

    /// Verifiziert die Audit-Chains aller Geräte.
    /// Jede Device-Chain wird einzeln geprüft.
    /// Ein Merge-Hash wird über alle Chain-Endpunkte berechnet.
    static func verifyCrossDevice(modelContainer: ModelContainer) -> CrossDeviceVerification {
        let context = ModelContext(modelContainer)

        // Alle Audit-Entries laden
        let descriptor = FetchDescriptor<AuditLogEntry>(
            sortBy: [SortDescriptor(\.timestamp, order: .forward)]
        )
        let allEntries = (try? context.fetch(descriptor)) ?? []

        // Nach Device gruppieren
        var byDevice: [String: [AuditLogEntry]] = [:]
        for entry in allEntries {
            byDevice[entry.deviceId, default: []].append(entry)
        }

        // Jede Device-Chain einzeln verifizieren
        var digests: [DeviceChainDigest] = []

        for (deviceId, entries) in byDevice.sorted(by: { $0.key < $1.key }) {
            let sorted = entries.sorted { $0.timestamp < $1.timestamp }
            let isValid = verifyDeviceChain(sorted)

            digests.append(DeviceChainDigest(
                deviceId: deviceId,
                entryCount: sorted.count,
                latestHash: sorted.last?.chainHash ?? "GENESIS",
                latestTimestamp: sorted.last?.timestamp,
                isChainValid: isValid
            ))
        }

        // Merge-Hash: Deterministischer Hash über alle Device-Chain-Endpunkte
        let mergeHash = computeMergeHash(digests: digests)

        return CrossDeviceVerification(
            allChainsValid: digests.allSatisfy { $0.isChainValid },
            deviceDigests: digests,
            mergeHash: mergeHash,
            totalEntries: allEntries.count,
            deviceCount: byDevice.count
        )
    }

    /// Erstellt einen menschenlesbaren Bericht der Cross-Device-Verification.
    static func verificationReport(modelContainer: ModelContainer) -> String {
        let result = verifyCrossDevice(modelContainer: modelContainer)

        var lines: [String] = []
        lines.append("═══ iMOPS AUDIT CROSS-DEVICE REPORT ═══")
        lines.append("Zeitpunkt: \(Date())")
        lines.append("Geräte: \(result.deviceCount)")
        lines.append("Gesamt-Einträge: \(result.totalEntries)")
        lines.append("Merge-Hash: \(String(result.mergeHash.prefix(16)))...")
        lines.append("Status: \(result.allChainsValid ? "ALLE CHAINS VALIDE" : "CHAIN-BRUCH ERKANNT")")
        lines.append("")

        for digest in result.deviceDigests {
            let status = digest.isChainValid ? "OK" : "BRUCH"
            let dateStr = digest.latestTimestamp.map { "\($0)" } ?? "—"
            lines.append("  Device: \(String(digest.deviceId.prefix(8)))...")
            lines.append("    Einträge: \(digest.entryCount)")
            lines.append("    Letzter Hash: \(String(digest.latestHash.prefix(16)))...")
            lines.append("    Letzter Eintrag: \(dateStr)")
            lines.append("    Chain-Status: \(status)")
        }

        lines.append("═══════════════════════════════════════")
        return lines.joined(separator: "\n")
    }

    // MARK: - Private

    /// Verifiziert die Hash-Chain eines einzelnen Geräts.
    /// Gleiche Logik wie AuditTrail.verifyIntegrity(), aber gefiltert auf ein Device.
    private static func verifyDeviceChain(_ entries: [AuditLogEntry]) -> Bool {
        var expectedHash = "GENESIS"

        for entry in entries {
            let computed = computeHash(
                previousHash: expectedHash,
                action: entry.action,
                key: entry.key,
                userId: entry.userId,
                timestamp: entry.timestamp
            )
            if computed != entry.chainHash {
                return false
            }
            expectedHash = entry.chainHash
        }
        return true
    }

    /// Hash-Berechnung — identisch mit AuditTrail.computeHash().
    /// Muss 1:1 übereinstimmen, damit die Verifikation funktioniert.
    private static func computeHash(
        previousHash: String,
        action: String,
        key: String?,
        userId: String,
        timestamp: Date
    ) -> String {
        let payload = "\(previousHash)|\(action)|\(key ?? "")|\(userId)|\(timestamp.timeIntervalSince1970)"
        let data = Data(payload.utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// Deterministischer Merge-Hash über alle Device-Chain-Endpunkte.
    /// Sortiert nach DeviceId → konkateniert Hashes → SHA256.
    /// Jedes Gerät berechnet denselben Merge-Hash wenn es dieselben Daten hat.
    private static func computeMergeHash(digests: [DeviceChainDigest]) -> String {
        let sorted = digests.sorted { $0.deviceId < $1.deviceId }
        let payload = sorted.map { "\($0.deviceId):\($0.latestHash)" }.joined(separator: "|")
        let data = Data(payload.utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
