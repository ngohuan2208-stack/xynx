import CryptoKit
import Foundation

enum StructuredDataFormat: String {
    case plistXML = "Property List (XML)"
    case plistBinary = "Property List (Binary)"
    case json = "JSON"
    case utf8Text = "Văn bản UTF-8"
    case binary = "Dữ liệu nhị phân"
}

enum PlistJSONTools {
    static func sha256Hex(of data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func sha256Hex(of url: URL) -> String? {
        guard let data = try? Data(contentsOf: url, options: [.mappedIfSafe]) else { return nil }
        return sha256Hex(of: data)
    }

    static func detectFormat(of data: Data, fileExtension: String) -> StructuredDataFormat {
        if data.count >= 6, String(data: data.prefix(6), encoding: .ascii) == "bplist" {
            return .plistBinary
        }
        if (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) != nil,
           fileExtension == "plist" || String(data: data.prefix(64), encoding: .utf8)?.contains("<!DOCTYPE plist") == true {
            return .plistXML
        }
        if fileExtension == "json" || ((try? JSONSerialization.jsonObject(with: data)) != nil && !data.isEmpty) {
            return .json
        }
        if String(data: data, encoding: .utf8) != nil {
            return .utf8Text
        }
        return .binary
    }

    static func convertPlistToXMLString(_ data: Data) throws -> String {
        let obj = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
        let xmlData = try PropertyListSerialization.data(fromPropertyList: obj, format: .xml, options: 0)
        guard let xml = String(data: xmlData, encoding: .utf8) else {
            throw NSError(domain: "Xynx.Plist", code: 1, userInfo: [NSLocalizedDescriptionKey: "Không thể mã hóa XML UTF-8."])
        }
        return xml
    }

    static func convertXMLPlistToBinary(_ xmlText: String) throws -> Data {
        guard let raw = xmlText.data(using: .utf8) else {
            throw NSError(domain: "Xynx.Plist", code: 2, userInfo: [NSLocalizedDescriptionKey: "Văn bản không phải UTF-8 hợp lệ."])
        }
        let obj = try PropertyListSerialization.propertyList(from: raw, options: [], format: nil)
        return try PropertyListSerialization.data(fromPropertyList: obj, format: .binary, options: 0)
    }

    static func validatePlist(_ text: String) -> Error? {
        guard let data = text.data(using: .utf8) else {
            return NSError(domain: "Xynx.Plist", code: 3, userInfo: [NSLocalizedDescriptionKey: "Không thể chuyển sang UTF-8."])
        }
        do {
            _ = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)
            return nil
        } catch {
            return error
        }
    }

    static func validateJSON(_ text: String) -> Error? {
        guard let data = text.data(using: .utf8) else {
            return NSError(domain: "Xynx.JSON", code: 1, userInfo: [NSLocalizedDescriptionKey: "Không thể chuyển sang UTF-8."])
        }
        do {
            _ = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
            return nil
        } catch {
            return error
        }
    }

    static func prettyPrintJSON(_ text: String) throws -> String {
        guard let data = text.data(using: .utf8) else {
            throw NSError(domain: "Xynx.JSON", code: 2, userInfo: [NSLocalizedDescriptionKey: "Không phải UTF-8 hợp lệ."])
        }
        let obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        let pretty = try JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys])
        guard let output = String(data: pretty, encoding: .utf8) else {
            throw NSError(domain: "Xynx.JSON", code: 3, userInfo: [NSLocalizedDescriptionKey: "Không thể định dạng JSON."])
        }
        return output
    }

    /// Deep merges `patch` into `base` for dictionary keys while replacing arrays/scalars.
    static func deepMerge(base: [String: Any], patch: [String: Any]) -> [String: Any] {
        var merged = base
        for (key, value) in patch {
            if let patchDict = value as? [String: Any],
               let baseDict = base[key] as? [String: Any] {
                merged[key] = deepMerge(base: baseDict, patch: patchDict)
            } else {
                merged[key] = value
            }
        }
        return merged
    }

    static func mergePlist(baseData: Data, patchData: Data) throws -> Data {
        var format: PropertyListSerialization.PropertyListFormat = .xml
        let baseObj = try PropertyListSerialization.propertyList(from: baseData, options: [], format: &format)
        let patchObj = try PropertyListSerialization.propertyList(from: patchData, options: [], format: nil)

        guard let baseDict = baseObj as? [String: Any],
              let patchDict = patchObj as? [String: Any] else {
            return patchData
        }

        let merged = deepMerge(base: baseDict, patch: patchDict)
        return try PropertyListSerialization.data(fromPropertyList: merged, format: format, options: 0)
    }

    static func mergeJSON(baseData: Data, patchData: Data) throws -> Data {
        let baseObj = try JSONSerialization.jsonObject(with: baseData, options: [])
        let patchObj = try JSONSerialization.jsonObject(with: patchData, options: [])

        guard let baseDict = baseObj as? [String: Any],
              let patchDict = patchObj as? [String: Any] else {
            return patchData
        }

        let merged = deepMerge(base: baseDict, patch: patchDict)
        return try JSONSerialization.data(withJSONObject: merged, options: [.prettyPrinted, .sortedKeys])
    }
}
