//
//  ValueCoder.swift
//  iMOPS-Gastro-Grid
//
//  Source: iMOPS-Haccp (einziges Vorkommen)
//
//  Type-safe serialization for the iMOPS event journal.
//  Encodes Any values to String with type prefix, decodes back.
//  Format: "S:string" | "I:42" | "D:3.14" | "B:true" | "T:1707389400.123"
//
//  Phase 9: Date-Typ hinzugefuegt ("T:" Prefix)
//
//  Pipeline: TheBrain.set() → encode() → Journal → decode() → applyEventForReplay()
//  Muss 1:1 mit iMOPSEvent.value: String? zusammenpassen.
//

import Foundation
import os

private let logger = Logger(subsystem: "com.deadrabbit.imops", category: "ValueCoder")

enum ValueCoder {

    // MARK: - Encode

    /// Encode a typed value to a prefixed string for journal storage.
    /// Returns nil for unsupported types.
    static func encode(_ value: Any) -> String? {
        switch value {
        case let s as String:
            return "S:\(s)"
        case let b as Bool:
            // Bool vor Int pruefen (Bool ist in Swift ein Int-Subtyp)
            return "B:\(b)"
        case let i as Int:
            return "I:\(i)"
        case let d as Date:
            // Phase 9: Date-Support via TimeInterval
            return "T:\(d.timeIntervalSince1970)"
        case let d as Double:
            return "D:\(d)"
        default:
            logger.warning("Unbekannter Typ \(String(describing: type(of: value))) fuer Wert: \(String(describing: value))")
            return "S:\(String(describing: value))"
        }
    }

    // MARK: - Decode

    /// Decode a prefixed string back to its original typed value.
    static func decode(_ encoded: String) -> Any? {
        guard encoded.count >= 2,
              let colon = encoded.firstIndex(of: ":"),
              colon == encoded.index(encoded.startIndex, offsetBy: 1) else {
            // No valid prefix → treat as raw string
            return encoded
        }

        let prefix = encoded[encoded.startIndex]
        let payload = String(encoded[encoded.index(after: colon)...])

        switch prefix {
        case "S": return payload
        case "I": return Int(payload)
        case "D": return Double(payload)
        case "B": return payload == "true"
        case "T":
            // Phase 9: Date-Support
            if let ti = Double(payload) {
                return Date(timeIntervalSince1970: ti)
            }
            return payload
        default:  return payload
        }
    }
}
