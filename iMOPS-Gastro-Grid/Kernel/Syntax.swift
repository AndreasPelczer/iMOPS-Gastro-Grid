//
//  Syntax.swift
//  iMOPS-Gastro-Grid
//
//  Kernel-Syntax 1.0 (Safety Edition)
//  Identisch in beiden Quellprojekten (iMOPS-Haccp + test25B)
//  - Typed Paths (weniger Vertipper)
//  - iMOPS DSL bleibt: SET/GET/GOTO
//

import Foundation

// MARK: - Typed Paths (BrainPath)

/// Namespaces: das sind deine "Global Root Nodes"
/// Wir halten das bewusst simpel und erweiterbar.
enum BrainNamespace: String {
    case nav = "^NAV"
    case sys = "^SYS"
    case task = "^TASK"
    case archive = "^ARCHIVE"
    case brigade = "^BRIGADE"
    // Phase 7: Dispatcher & MA-Zuweisung
    case user = "^USER"
    case auftrag = "^AUFTRAG"
    case einsatz = "^EINSATZ"
    case schritt = "^SCHRITT"
    case zuordnung = "^ZUORDNUNG"
    // Multi-Betrieb
    case betrieb = "^BETRIEB"
    // Phase A: Stammdaten
    case produkt = "^PRODUKT"
    case zutat = "^ZUTAT"
    case lexikon = "^LEXIKON"
    // Allergen-Aufroller (28.11.2026)
    case aufroll = "^AUFROLL"      // gerechnetes Ergebnis je Rezept
    case zutatmap = "^ZUTATMAP"    // bestaetigte Zutat -> Produkt
    case etikett = "^ETIKETT"      // Beleg eines gelesenen Lieferanten-Etiketts
}

/// BrainPath kapselt einen Global-Key.
/// Vorteil: du baust Keys kontrolliert zusammen, statt überall Strings zu tippen.
struct BrainPath: Hashable, CustomStringConvertible {
    let raw: String
    var description: String { raw }

    private init(_ raw: String) { self.raw = raw }

    // MARK: - Standard Factory Methods

    static func nav(_ key: String) -> BrainPath {
        BrainPath("\(BrainNamespace.nav.rawValue).\(key)")
    }

    static func sys(_ key: String) -> BrainPath {
        BrainPath("\(BrainNamespace.sys.rawValue).\(key)")
    }

    static func task(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.task.rawValue).\(id).\(field)")
    }

    static func archive(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.archive.rawValue).\(id).\(field)")
    }

    static func brigade(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.brigade.rawValue).\(id).\(field)")
    }

    // MARK: - Phase 7 Namespaces

    static func user(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.user.rawValue).\(id).\(field)")
    }

    static func auftrag(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.auftrag.rawValue).\(id).\(field)")
    }

    static func einsatz(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.einsatz.rawValue).\(id).\(field)")
    }

    static func schritt(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.schritt.rawValue).\(id).\(field)")
    }

    /// Zuordnung: Composite-Key aus Schritt-ID + User-ID
    static func zuordnung(_ schrittId: String, _ userId: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.zuordnung.rawValue).\(schrittId).\(userId).\(field)")
    }

    // MARK: - Multi-Betrieb

    static func betrieb(_ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.betrieb.rawValue).\(field)")
    }

    static func betrieb(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.betrieb.rawValue).\(id).\(field)")
    }

    // MARK: - Phase A: Stammdaten

    static func produkt(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.produkt.rawValue).\(id).\(field)")
    }

    static func zutat(_ productId: String, _ index: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.zutat.rawValue).\(productId).\(index).\(field)")
    }

    static func lexikon(_ id: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.lexikon.rawValue).\(id).\(field)")
    }

    // MARK: - Allergen-Aufroller

    /// Gerechnetes Allergen-/Zusatzstoff-Ergebnis eines Rezepts.
    static func aufroll(_ rezeptID: String, _ field: String) -> BrainPath {
        BrainPath("\(BrainNamespace.aufroll.rawValue).\(rezeptID).\(field)")
    }

    /// Bestaetigte Zuordnung Zutatenname -> Produkt-ID.
    /// Schluessel MUSS ueber ZutatName.schluessel() laufen: TheBrain verbietet Leerzeichen.
    static func zutatmap(_ schluessel: String) -> BrainPath {
        BrainPath("\(BrainNamespace.zutatmap.rawValue).\(schluessel)")
    }
}

// MARK: - iMOPS DSL

/// iMOPS-Kurzbefehle (Terminal-Syntax)
/// Wir bieten beides:
/// - SET/GET mit BrainPath (empfohlen)
/// - SET/GET mit String (Legacy, falls du noch schnell testen willst)
struct iMOPS {

    // MARK: Typed (empfohlen)

    static func SET(_ path: BrainPath, _ value: Any) {
        TheBrain.shared.set(path.raw, value)
    }

    static func GET<T>(_ path: BrainPath) -> T? {
        TheBrain.shared.get(path.raw)
    }

    static func KILL(_ path: BrainPath) {
        TheBrain.shared.kill(path.raw)
    }

    static func KILLTREE(_ prefix: BrainPath) {
        TheBrain.shared.killTree(prefix: prefix.raw)
    }

    /// Standortwechsel (Router im Kernel)
    static func GOTO(_ location: String) {
        SET(.nav("LOCATION"), location)
    }

    // MARK: Legacy (optional)

    static func SET(_ path: String, _ value: Any) {
        TheBrain.shared.set(path, value)
    }

    static func GET<T>(_ path: String) -> T? {
        TheBrain.shared.get(path)
    }
}
