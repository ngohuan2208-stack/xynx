import Foundation

enum GestaltValueType: String, CaseIterable, Identifiable {
    case bool = "Bool"
    case string = "String"
    case number = "Number"

    var id: String { rawValue }
}

struct GestaltKeyEntry: Identifiable, Hashable {
    var id: String { "\(scope):\(key)" }
    let scope: String
    let key: String
    let valueType: String
    let valueDescription: String
    let isBool: Bool
    let boolValue: Bool?
    let editableType: GestaltValueType?
}

struct GestaltDiffEntry: Identifiable, Hashable {
    var id: String { key }
    let key: String
    let oldValue: String
    let newValue: String
}

/// Reads and edits a real user-imported `com.apple.MobileGestalt.plist` inside `XynxWorkspace/Tweaks/`.
/// Supports XML and binary plists, dynamic key parsing, Bool/String/Number edits, adding/deleting keys,
/// SHA-256 backup-before-write, and XML export.
final class MobileGestaltEditor {
    private let store: WorkspaceStore

    init(store: WorkspaceStore) {
        self.store = store
    }

    var currentFileURL: URL? {
        store.importedMobileGestaltURL()
    }

    var hasImportedFile: Bool {
        currentFileURL != nil
    }

    func loadAllEntries() -> [GestaltKeyEntry] {
        guard let url = currentFileURL,
              let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            return []
        }

        var entries: [GestaltKeyEntry] = []

        if let extra = plist["CacheExtra"] as? [String: Any] {
            for (key, value) in extra {
                entries.append(makeEntry(scope: "CacheExtra", key: key, value: value))
            }
        }

        for (key, value) in plist where key != "CacheExtra" {
            if value is [String: Any] { continue }
            entries.append(makeEntry(scope: "Root", key: key, value: value))
        }

        return entries.sorted { lhs, rhs in
            if lhs.scope != rhs.scope { return lhs.scope == "CacheExtra" }
            return lhs.key.localizedCaseInsensitiveCompare(rhs.key) == .orderedAscending
        }
    }

    func loadBoolFlags() -> [String: Bool] {
        Dictionary(uniqueKeysWithValues: loadAllEntries().compactMap { entry in
            guard entry.scope == "CacheExtra", entry.isBool, let val = entry.boolValue else { return nil }
            return (entry.key, val)
        })
    }

    func computeBoolDiff(newFlags: [String: Bool]) -> [GestaltDiffEntry] {
        let current = loadBoolFlags()
        var diff: [GestaltDiffEntry] = []
        for (key, newVal) in newFlags.sorted(by: { $0.key < $1.key }) {
            let oldVal = current[key]
            if oldVal != newVal {
                diff.append(GestaltDiffEntry(
                    key: key,
                    oldValue: oldVal.map { $0 ? "true" : "false" } ?? "(chưa có)",
                    newValue: newVal ? "true" : "false"
                ))
            }
        }
        return diff
    }

    func applyBoolFlags(_ newFlags: [String: Bool], saveAsBinary: Bool = false) throws -> BackupSnapshot {
        try mutateCacheExtra(label: "Backup MobileGestalt trước khi lưu cờ Bool", saveAsBinary: saveAsBinary) { extra in
            for (key, value) in newFlags {
                extra[key] = value
            }
        }
    }

    func setExtraValue(key: String, type: GestaltValueType, rawValue: String, saveAsBinary: Bool = false) throws -> BackupSnapshot {
        let cleanedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedKey.isEmpty else {
            throw NSError(domain: "Xynx.Gestalt", code: 2, userInfo: [NSLocalizedDescriptionKey: "Tên khóa không được để trống."])
        }

        let converted: Any
        switch type {
        case .bool:
            converted = (rawValue as NSString).boolValue
        case .string:
            converted = rawValue
        case .number:
            if let intVal = Int(rawValue.trimmingCharacters(in: .whitespaces)) {
                converted = intVal
            } else if let dblVal = Double(rawValue.trimmingCharacters(in: .whitespaces)) {
                converted = dblVal
            } else {
                throw NSError(domain: "Xynx.Gestalt", code: 3, userInfo: [NSLocalizedDescriptionKey: "Giá trị Number không hợp lệ."])
            }
        }

        return try mutateCacheExtra(label: "Backup MobileGestalt trước khi sửa \(cleanedKey)", saveAsBinary: saveAsBinary) { extra in
            extra[cleanedKey] = converted
        }
    }

    func deleteExtraKey(_ key: String, saveAsBinary: Bool = false) throws -> BackupSnapshot {
        try mutateCacheExtra(label: "Backup MobileGestalt trước khi xóa \(key)", saveAsBinary: saveAsBinary) { extra in
            extra.removeValue(forKey: key)
        }
    }

    private func mutateCacheExtra(label: String, saveAsBinary: Bool, mutate: (inout [String: Any]) -> Void) throws -> BackupSnapshot {
        guard let url = currentFileURL else {
            throw NSError(domain: "Xynx.Gestalt", code: 1, userInfo: [NSLocalizedDescriptionKey: "Chưa nhập tệp com.apple.MobileGestalt.plist nào."])
        }

        let snapshot = try store.createBackupSnapshot(for: url, label: label)

        let data = try Data(contentsOf: url)
        var detectedFormat: PropertyListSerialization.PropertyListFormat = .xml
        var plist = (try PropertyListSerialization.propertyList(from: data, options: [], format: &detectedFormat) as? [String: Any]) ?? [:]
        var extra = (plist["CacheExtra"] as? [String: Any]) ?? [:]

        mutate(&extra)
        plist["CacheExtra"] = extra

        let outputFormat: PropertyListSerialization.PropertyListFormat = saveAsBinary ? .binary : .xml
        let encoded = try PropertyListSerialization.data(fromPropertyList: plist, format: outputFormat, options: 0)
        try encoded.write(to: url, options: .atomic)
        return snapshot
    }

    func readRawXML() -> String {
        guard let url = currentFileURL,
              let data = try? Data(contentsOf: url) else {
            return "Chưa nhập tệp MobileGestalt nào."
        }
        if let xml = try? PlistJSONTools.convertPlistToXMLString(data) {
            return xml
        }
        return String(data: data, encoding: .utf8) ?? "Không thể chuyển đổi tệp nhị phân."
    }

    func currentFileFormatLabel() -> String {
        guard let url = currentFileURL,
              let data = try? Data(contentsOf: url) else {
            return "Chưa có"
        }
        return PlistJSONTools.detectFormat(of: data, fileExtension: url.pathExtension.lowercased()).rawValue
    }

    func currentSHA256Short() -> String {
        guard let url = currentFileURL,
              let hash = PlistJSONTools.sha256Hex(of: url) else {
            return "—"
        }
        return String(hash.prefix(12))
    }

    private func makeEntry(scope: String, key: String, value: Any) -> GestaltKeyEntry {
        if let num = value as? NSNumber {
            if CFGetTypeID(num) == CFBooleanGetTypeID() {
                let b = num.boolValue
                return GestaltKeyEntry(
                    scope: scope,
                    key: key,
                    valueType: "Bool",
                    valueDescription: b ? "true" : "false",
                    isBool: true,
                    boolValue: b,
                    editableType: scope == "CacheExtra" ? .bool : nil
                )
            }
            return GestaltKeyEntry(
                scope: scope,
                key: key,
                valueType: "Number",
                valueDescription: num.stringValue,
                isBool: false,
                boolValue: nil,
                editableType: scope == "CacheExtra" ? .number : nil
            )
        }
        if let str = value as? String {
            return GestaltKeyEntry(
                scope: scope,
                key: key,
                valueType: "String",
                valueDescription: str,
                isBool: false,
                boolValue: nil,
                editableType: scope == "CacheExtra" ? .string : nil
            )
        }
        if let arr = value as? [Any] {
            return GestaltKeyEntry(scope: scope, key: key, valueType: "Array", valueDescription: "\(arr.count) phần tử", isBool: false, boolValue: nil, editableType: nil)
        }
        if let data = value as? Data {
            return GestaltKeyEntry(scope: scope, key: key, valueType: "Data", valueDescription: "\(data.count) bytes", isBool: false, boolValue: nil, editableType: nil)
        }
        return GestaltKeyEntry(scope: scope, key: key, valueType: String(describing: type(of: value)), valueDescription: String(describing: value), isBool: false, boolValue: nil, editableType: nil)
    }
}
