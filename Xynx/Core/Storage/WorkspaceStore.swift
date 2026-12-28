import Foundation

struct BackupSnapshot: Identifiable, Codable, Hashable {
    let id: UUID
    let label: String
    let createdAt: Date
    let relativePath: String
    let byteSize: Int64
}

struct WorkspaceFileItem: Identifiable, Hashable {
    var id: String { url.path }
    let url: URL
    let name: String
    let relativePath: String
    let isDirectory: Bool
    let byteSize: Int64
    let modifiedAt: Date?

    var formattedSize: String {
        if isDirectory { return "Thư mục" }
        return ByteCountFormatter.string(fromByteCount: byteSize, countStyle: .file)
    }

    var fileExtension: String {
        url.pathExtension.lowercased()
    }
}

final class WorkspaceStore {
    let fileManager = FileManager.default
    let rootURL: URL
    let patchesURL: URL
    let backupsURL: URL
    let containersURL: URL
    let iconsURL: URL
    let gestaltSampleURL: URL

    init() {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.rootURL = documents.appendingPathComponent("XynxWorkspace", isDirectory: true)
        self.patchesURL = rootURL.appendingPathComponent("Patches", isDirectory: true)
        self.backupsURL = rootURL.appendingPathComponent("Backups", isDirectory: true)
        self.containersURL = rootURL.appendingPathComponent("Containers", isDirectory: true)
        self.iconsURL = rootURL.appendingPathComponent("Icons", isDirectory: true)
        self.gestaltSampleURL = rootURL
            .appendingPathComponent("Tweaks", isDirectory: true)
            .appendingPathComponent("com.apple.MobileGestalt.plist")

        bootstrapDirectories()
        seedSampleDataIfNeeded()
    }

    private func bootstrapDirectories() {
        let dirs = [
            patchesURL,
            backupsURL,
            containersURL.appendingPathComponent("Application", isDirectory: true),
            containersURL.appendingPathComponent("AppGroup", isDirectory: true),
            iconsURL,
            gestaltSampleURL.deletingLastPathComponent()
        ]
        for dir in dirs {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    private func seedSampleDataIfNeeded() {
        // Seed a sample MobileGestalt plist for safe local preview/editing.
        if !fileManager.fileExists(atPath: gestaltSampleURL.path) {
            let sampleDict: [String: Any] = [
                "CacheExtra": [
                    "oBbtJ8x+s1q0OkaiocPuog": "iPhone",
                    "DynamicIslandEnabled": false,
                    "AlwaysOnDisplayEnabled": false,
                    "ProMotionUIPreferred": false,
                    "CameraButtonEnabled": false,
                    "StageManagerSupported": false
                ],
                "ArtworkDeviceSubType": 2556,
                "ProductType": "iPhone15,2",
                "BuildVersion": "22A3354"
            ]
            if let data = try? PropertyListSerialization.data(fromPropertyList: sampleDict, format: .xml, options: 0) {
                try? data.write(to: gestaltSampleURL, options: .atomic)
            }
        }

        // Seed a sample container structure so the Files browser is immediately useful.
        let sampleAppPrefs = containersURL
            .appendingPathComponent("Application/com.example.demoapp/Library/Preferences/com.example.demoapp.plist")
        if !fileManager.fileExists(atPath: sampleAppPrefs.path) {
            try? fileManager.createDirectory(at: sampleAppPrefs.deletingLastPathComponent(), withIntermediateDirectories: true)
            let prefs: [String: Any] = [
                "themeMode": "obsidian",
                "compactLayout": true,
                "customBadgeText": "XYNX"
            ]
            if let data = try? PropertyListSerialization.data(fromPropertyList: prefs, format: .xml, options: 0) {
                try? data.write(to: sampleAppPrefs, options: .atomic)
            }
        }

        let sampleGroupConfig = containersURL
            .appendingPathComponent("AppGroup/group.com.example.shared/Library/Preferences/shared_config.json")
        if !fileManager.fileExists(atPath: sampleGroupConfig.path) {
            try? fileManager.createDirectory(at: sampleGroupConfig.deletingLastPathComponent(), withIntermediateDirectories: true)
            let json = """
            {
              "enabled": true,
              "displayName": "Xynx Shared Group",
              "accentHex": "#22D3EE"
            }
            """
            try? json.data(using: .utf8)?.write(to: sampleGroupConfig, options: .atomic)
        }

        // Seed a starter .3105-compatible patch workspace.
        let starterPatchDir = patchesURL.appendingPathComponent("XynxStarterTheme", isDirectory: true)
        if !fileManager.fileExists(atPath: starterPatchDir.path) {
            let settingsURL = starterPatchDir.appendingPathComponent("settings.json")
            let targetURL = starterPatchDir
                .appendingPathComponent("Application/com.example.demoapp/Library/Preferences/com.example.demoapp.plist")
            try? fileManager.createDirectory(at: targetURL.deletingLastPathComponent(), withIntermediateDirectories: true)

            let settingsJSON = """
            {
              "schemaVersion": 1,
              "name": "Xynx Starter Theme",
              "author": "Xynx Studio",
              "description": "Gói mẫu tương thích cấu trúc workspace .3105 để thử nghiệm ánh xạ plist và biến tùy chỉnh.",
              "fields": [
                {
                  "id": "custom_badge",
                  "label": "Nhãn hiển thị",
                  "type": "string",
                  "default": "XYNX"
                },
                {
                  "id": "compact_mode",
                  "label": "Bố cục gọn",
                  "type": "bool",
                  "default": true
                },
                {
                  "id": "theme_style",
                  "label": "Phong cách màu",
                  "type": "select",
                  "default": "obsidian",
                  "options": ["obsidian", "cyan_glass", "indigo_night"]
                }
              ]
            }
            """
            try? settingsJSON.data(using: .utf8)?.write(to: settingsURL, options: .atomic)

            let patchPlist: [String: Any] = [
                "themeMode": "${theme_style}",
                "compactLayout": true,
                "customBadgeText": "${custom_badge}"
            ]
            if let data = try? PropertyListSerialization.data(fromPropertyList: patchPlist, format: .xml, options: 0) {
                try? data.write(to: targetURL, options: .atomic)
            }
        }
    }

    func listItems(in directory: URL) -> [WorkspaceFileItem] {
        guard let urls = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return urls.map { url in
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey])
            let isDir = values?.isDirectory ?? false
            let size = Int64(values?.fileSize ?? 0)
            let relative = url.path.replacingOccurrences(of: rootURL.path + "/", with: "")
            return WorkspaceFileItem(
                url: url,
                name: url.lastPathComponent,
                relativePath: relative,
                isDirectory: isDir,
                byteSize: size,
                modifiedAt: values?.contentModificationDate
            )
        }
        .sorted { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory { return lhs.isDirectory && !rhs.isDirectory }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    func createBackupSnapshot(for fileURL: URL, label: String) throws -> BackupSnapshot {
        let data = try Data(contentsOf: fileURL)
        let id = UUID()
        let filename = "\(id.uuidString)-\(fileURL.lastPathComponent)"
        let backupURL = backupsURL.appendingPathComponent(filename)
        try data.write(to: backupURL, options: .atomic)

        let snapshot = BackupSnapshot(
            id: id,
            label: label,
            createdAt: Date(),
            relativePath: filename,
            byteSize: Int64(data.count)
        )
        var history = loadBackups()
        history.insert(snapshot, at: 0)
        saveBackups(history)
        return snapshot
    }

    func restoreBackup(_ snapshot: BackupSnapshot, to destinationURL: URL) throws {
        let backupURL = backupsURL.appendingPathComponent(snapshot.relativePath)
        let data = try Data(contentsOf: backupURL)
        try fileManager.createDirectory(at: destinationURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: destinationURL, options: .atomic)
    }

    func loadBackups() -> [BackupSnapshot] {
        let indexURL = backupsURL.appendingPathComponent("index.json")
        guard let data = try? Data(contentsOf: indexURL),
              let items = try? JSONDecoder().decode([BackupSnapshot].self, from: data) else {
            return []
        }
        return items
    }

    func deleteBackup(_ snapshot: BackupSnapshot) {
        let backupURL = backupsURL.appendingPathComponent(snapshot.relativePath)
        try? fileManager.removeItem(at: backupURL)
        let remaining = loadBackups().filter { $0.id != snapshot.id }
        saveBackups(remaining)
    }

    private func saveBackups(_ items: [BackupSnapshot]) {
        let indexURL = backupsURL.appendingPathComponent("index.json")
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    func calculateTemporaryCacheSize() -> Int64 {
        let tempURL = fileManager.temporaryDirectory
        guard let enumerator = fileManager.enumerator(
            at: tempURL,
            includingPropertiesForKeys: [.fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    func clearTemporaryCache() -> Int64 {
        let removedBytes = calculateTemporaryCacheSize()
        let tempURL = fileManager.temporaryDirectory
        if let items = try? fileManager.contentsOfDirectory(at: tempURL, includingPropertiesForKeys: nil) {
            for item in items {
                try? fileManager.removeItem(at: item)
            }
        }
        return removedBytes
    }
}
