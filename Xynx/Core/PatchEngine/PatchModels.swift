import Foundation

/// Schema matching the `.3105` patch workspace `settings.json` format.
struct PatchSettingsSchema: Codable, Hashable {
    var schemaVersion: Int
    var name: String?
    var author: String?
    var description: String?
    var passwordProtected: Bool?
    var fields: [PatchSettingField]

    init(
        schemaVersion: Int = 1,
        name: String? = nil,
        author: String? = nil,
        description: String? = nil,
        passwordProtected: Bool? = false,
        fields: [PatchSettingField] = []
    ) {
        self.schemaVersion = schemaVersion
        self.name = name
        self.author = author
        self.description = description
        self.passwordProtected = passwordProtected
        self.fields = fields
    }
}

struct PatchSettingField: Identifiable, Codable, Hashable {
    enum FieldType: String, Codable {
        case string
        case bool
        case select
        case number
    }

    let id: String
    let label: String
    let type: FieldType
    let multiline: Bool?
    let placeholder: String?
    let defaultValue: JSONValue?
    let options: [String]?

    enum CodingKeys: String, CodingKey {
        case id
        case label
        case type
        case multiline
        case placeholder
        case defaultValue = "default"
        case options
    }
}

/// Lightweight Codable wrapper for heterogeneous JSON defaults in `settings.json`.
enum JSONValue: Codable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let bool = try? container.decode(Bool.self) {
            self = .bool(bool)
        } else if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else if let string = try? container.decode(String.self) {
            self = .string(string)
        } else {
            self = .null
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let s): try container.encode(s)
        case .number(let n): try container.encode(n)
        case .bool(let b): try container.encode(b)
        case .null: try container.encodeNil()
        }
    }

    var stringValue: String {
        switch self {
        case .string(let s): return s
        case .number(let n): return n.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(n)) : String(n)
        case .bool(let b): return b ? "true" : "false"
        case .null: return ""
        }
    }

    var boolValue: Bool {
        switch self {
        case .bool(let b): return b
        case .string(let s): return (s as NSString).boolValue
        case .number(let n): return n != 0
        case .null: return false
        }
    }
}

struct PatchTargetMapping: Identifiable, Hashable {
    enum Mode: String, CaseIterable, Identifiable {
        case replaceFile = "Thay thế toàn bộ file"
        case mergePlist = "Sửa nội dung plist"
        case mergeJSON = "Sửa nội dung JSON"

        var id: String { rawValue }
    }

    var id: String { "\(scope.rawValue):\(containerIdentifier):\(relativePath)" }
    let scope: ContainerDescriptor.Kind
    let containerIdentifier: String
    let relativePath: String
    let sourceFileURL: URL
    var mode: Mode
}

struct PatchPackage: Identifiable, Hashable {
    var id: String { directoryURL.path }
    let directoryURL: URL
    let name: String
    let settings: PatchSettingsSchema
    let mappings: [PatchTargetMapping]

    var uniqueIdentifiers: [String] {
        Array(Set(mappings.map { "\($0.scope.rawValue): \($0.containerIdentifier)" })).sorted()
    }
}

struct PatchApplyResult: Identifiable {
    let id = UUID()
    let appliedFiles: Int
    let backupSnapshots: [BackupSnapshot]
    let notes: [String]
}
