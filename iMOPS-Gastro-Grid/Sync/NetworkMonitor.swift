//
//  NetworkMonitor.swift
//  iMOPS-Gastro-Grid
//
//  Multi-Device Phase: Netzwerk-Überwachung für opportunistischen Sync.
//
//  Aufgabe:
//  - Erkennt ob WLAN/Mobilfunk verfügbar ist
//  - Triggert SyncEngine wenn Verbindung wiederhergestellt wird
//  - Setzt SyncEngine auf .offline wenn Verbindung verloren geht
//
//  "Die Küche hört nicht auf zu arbeiten, weil das WLAN ausfällt."
//  → App bleibt voll funktionsfähig. Sync holt nach, wenn Netz wieder da.
//

import Foundation
import Network
import Observation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "Network")

/// Netzwerk-Monitor für den Multi-Device Sync.
/// Nutzt NWPathMonitor (Apple-native, kein externer Framework).
@available(iOS 17.0, *)
@Observable
final class NetworkMonitor {

    /// Ist das Gerät aktuell online?
    private(set) var isConnected: Bool = false

    /// Verbindungstyp (wifi, cellular, wiredEthernet, ...)
    private(set) var connectionType: String = "none"

    /// Callback wenn Verbindung wiederhergestellt wird
    var onReconnect: (() -> Void)?

    private let monitor = NWPathMonitor()
    private let monitorQueue = DispatchQueue(label: "imops.network.monitor", qos: .utility)
    private var wasConnected = false

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }

            let connected = path.status == .satisfied
            let type: String = {
                if path.usesInterfaceType(.wifi) { return "wifi" }
                if path.usesInterfaceType(.cellular) { return "cellular" }
                if path.usesInterfaceType(.wiredEthernet) { return "ethernet" }
                return "other"
            }()

            DispatchQueue.main.async {
                self.isConnected = connected
                self.connectionType = connected ? type : "none"

                // Reconnect-Erkennung: War offline, jetzt online → Sync triggern
                if connected && !self.wasConnected {
                    logger.info("Verbindung wiederhergestellt (\(type)). Triggere Sync...")
                    self.onReconnect?()
                }

                if !connected && self.wasConnected {
                    logger.warning("Verbindung verloren. Sync pausiert.")
                }

                self.wasConnected = connected
            }
        }

        monitor.start(queue: monitorQueue)
        logger.info("Monitor gestartet.")
    }

    deinit {
        monitor.cancel()
    }
}
