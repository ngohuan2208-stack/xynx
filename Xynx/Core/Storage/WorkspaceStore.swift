import Foundation

struct BackupSnapshot: Identifiable, Codable, Hashable {
    let id: UUID
    let label: String
    let createdAt: Date
    let relativePath: String
    let originalRelativePath: String?
    let byteSize: Int64
    let sha256: String?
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

/// Manages real files inside `Documents/XynxWorkspace`.
/// No demo/sample system files or fake containers are generated on launch.
final class WorkspaceStore {
    let fileManager = FileManager.default
    let rootURL: URL
    let patchesURL: URL
    let backupsURL: URL
    let containersURL: URL
    let tweaksURL: URL
    let importsURL: URL

    init() {
        let documents = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.rootURL = documents.appendingPathComponent("XynxWorkspace", isDirectory: true)
        self.patchesURL = rootURL.appendingPathComponent("Patches", isDirectory: true)
        self.backupsURL = rootURL.appendingPathComponent("Backups", isDirectory: true)
        self.containersURL = rootURL.appendingPathComponent("Containers", isDirectory: true)
        self.tweaksURL = rootURL.appendingPathComponent("Tweaks", isDirectory: true)
        self.importsURL = rootURL.appendingPathComponent("Imports", isDirectory: true)

        bootstrapDirectories()
    }

    private func bootstrapDirectories() {
        let dirs = [
            patchesURL,
            backupsURL,
            containersURL.appendingPathComponent("Application", isDirectory: true),
            containersURL.appendingPathComponent("AppGroup", isDirectory: true),
            tweaksURL,
            importsURL
        ]
        for dir in dirs {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    /// Locates an imported MobileGestalt plist in `Tweaks/` if the user provided one.
    func importedMobileGestaltURL() -> URL? {
        let candidates = [
            tweaksURL.appendingPathComponent("com.apple.MobileGestalt.plist"),
            tweaksURL.appendingPathComponent("MobileGestalt.plist")
        ]
        return candidates.first(where: { fileManager.fileExists(atPath: $0.path) })
    }

    func importMobileGestalt(from sourceURL: URL) throws -> URL {
        let needsStop = sourceURL.startAccessingSecurityScopedResource()
        defer { if needsStop { sourceURL.stopAccessingSecurityScopedResource() } }

        let destination = tweaksURL.appendingPathComponent("com.apple.MobileGestalt.plist")
        let data = try Data(contentsOf: sourceURL)
        // Validate it is actually a parseable Property List before storing
        _ = try PropertyListSerialization.propertyList(from: data, options: [], format: nil)

        if fileManager.fileExists(atPath: destination.path) {
            _ = try createBackupSnapshot(for: destination, label: "Backup MobileGestalt trước khi thay thế")
            try fileManager.removeItem(at: destination)
        }
        try data.write(to: destination, options: .atomic)
        return destination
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
            let relative = relativePath(for: url)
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

    func relativePath(for url: URL) -> String {
        url.path.replacingOccurrences(of: rootURL.path + "/", with: "")
    }

    func createDirectory(named name: String, in parentURL: URL) throws -> URL {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !cleaned.isEmpty else {
            throw NSError(domain: "Xynx.FS", code: 1, userInfo: [NSLocalizedDescriptionKey: "Tên thư mục không được để trống."])
        }
        let target = parentURL.appendingPathComponent(cleaned, isDirectory: true)
        try fileManager.createDirectory(at: target, withIntermediateDirectories: true)
        return target
    }

    func createFile(named name: String, content: String, in parentURL: URL) throws -> URL {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !cleaned.isEmpty else {
            throw NSError(domain: "Xynx.FS", code: 2, userInfo: [NSLocalizedDescriptionKey: "Tên tệp không được để trống."])
        }
        let target = parentURL.appendingPathComponent(cleaned)
        let data = content.data(using: .utf8) ?? Data()
        try data.write(to: target, options: .atomic)
        return target
    }

    func renameItem(at url: URL, to newName: String) throws -> URL {
        let cleaned = newName.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !cleaned.isEmpty else {
            throw NSError(domain: "Xynx.FS", code: 3, userInfo: [NSLocalizedDescriptionKey: "Tên mới không được để trống."])
        }
        let target = url.deletingLastPathComponent().appendingPathComponent(cleaned)
        try fileManager.moveItem(at: url, to: target)
        return target
    }

    func deleteItem(at url: URL) throws {
        try fileManager.removeItem(at: url)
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
            originalRelativePath: relativePath(for: fileURL),
            byteSize: Int64(data.count),
            sha256: PlistJSONTools.sha256Hex(of: data)
        )
        var history = loadBackups()
        history.insert(snapshot, at: 0)
        saveBackups(history)
        return snapshot
    }

    func restoreBackup(_ snapshot: BackupSnapshot, to destinationURL: URL? = nil) throws -> URL {
        let backupURL = backupsURL.appendingPathComponent(snapshot.relativePath)
        let data = try Data(contentsOf: backupURL)

        let target: URL
        if let destinationURL {
            target = destinationURL
        } else if let rel = snapshot.originalRelativePath, !rel.isEmpty {
            target = rootURL.appendingPathComponent(rel)
        } else {
            throw NSError(domain: "Xynx.Backup", code: 1, userInfo: [NSLocalizedDescriptionKey: "Không xác định được đường dẫn khôi phục gốc."])
        }

        try fileManager.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: target, options: .atomic)
        return target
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
        directorySize(at: fileManager.temporaryDirectory)
    }

    func calculateWorkspaceSize() -> Int64 {
        directorySize(at: rootURL)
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

    private func directorySize(at url: URL) -> Int64 {
        guard let enumerator = fileManager.enumerator(
            at: url,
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
}
