import Foundation

/// Metadata parsed from a real `.tendies` archive imported into `XynxWorkspace/Wallpapers/`.
struct TendiesWallpaperPackage: Identifiable, Codable, Hashable {
    var id: String { fileName }
    let fileName: String
    let displayName: String
    let byteSize: Int64
    let sha256: String
    let entryCount: Int
    let descriptorCount: Int
    let previewRelativePath: String?
    let entriesPreview: [String]
    let importedAt: Date

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: byteSize, countStyle: .file)
    }

    var shortHash: String {
        String(sha256.prefix(12))
    }
}

/// Manages real `.tendies` archives: imports, inspects ZIP contents, extracts preview assets,
/// records staged selection inside `XynxWorkspace/Wallpapers/`, and deletes packages cleanly.
final class TendiesWallpaperManager {
    private let fileManager = FileManager.default
    private let store: WorkspaceStore
    private let accessProvider: SandboxAccessProvider

    let wallpapersURL: URL
    let extractedRootURL: URL
    let activeDescriptorURL: URL

    init(store: WorkspaceStore, accessProvider: SandboxAccessProvider) {
        self.store = store
        self.accessProvider = accessProvider
        self.wallpapersURL = store.rootURL.appendingPathComponent("Wallpapers", isDirectory: true)
        self.extractedRootURL = wallpapersURL.appendingPathComponent("Extracted", isDirectory: true)
        self.activeDescriptorURL = wallpapersURL.appendingPathComponent("staged_tendies.json")

        try? fileManager.createDirectory(at: wallpapersURL, withIntermediateDirectories: true)
        try? fileManager.createDirectory(at: extractedRootURL, withIntermediateDirectories: true)
    }

    func loadCatalog() -> [TendiesWallpaperPackage] {
        var items: [TendiesWallpaperPackage] = []
        let indexURL = wallpapersURL.appendingPathComponent("catalog.json")
        if let data = try? Data(contentsOf: indexURL),
           let decoded = try? JSONDecoder().decode([TendiesWallpaperPackage].self, from: data) {
            // Only keep entries whose real `.tendies` file still exists on disk
            items = decoded.filter {
                fileManager.fileExists(atPath: wallpapersURL.appendingPathComponent($0.fileName).path)
            }
        }

        let knownNames = Set(items.map(\.fileName))
        if let urls = try? fileManager.contentsOfDirectory(
            at: wallpapersURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) {
            for url in urls where url.pathExtension.lowercased() == "tendies" {
                let name = url.lastPathComponent
                guard !knownNames.contains(name) else { continue }
                if let inspected = try? inspectAndExtract(archiveURL: url) {
                    items.append(inspected)
                }
            }
        }

        saveCatalog(items)
        return items.sorted { $0.importedAt > $1.importedAt }
    }

    func loadStagedWallpaperID() -> String? {
        guard let data = try? Data(contentsOf: activeDescriptorURL),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return nil
        }
        return dict["stagedID"]
    }

    func importTendiesFile(from sourceURL: URL) throws -> TendiesWallpaperPackage {
        let needsStop = sourceURL.startAccessingSecurityScopedResource()
        defer { if needsStop { sourceURL.stopAccessingSecurityScopedResource() } }

        let fileName = sourceURL.lastPathComponent.lowercased().hasSuffix(".tendies")
            ? sourceURL.lastPathComponent
            : "\(sourceURL.deletingPathExtension().lastPathComponent).tendies"
        let destinationURL = wallpapersURL.appendingPathComponent(fileName)

        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        try fileManager.copyItem(at: sourceURL, to: destinationURL)

        let package: TendiesWallpaperPackage
        do {
            package = try inspectAndExtract(archiveURL: destinationURL)
        } catch {
            try? fileManager.removeItem(at: destinationURL)
            throw error
        }

        var catalog = loadCatalog().filter { $0.fileName != fileName }
        catalog.insert(package, at: 0)
        saveCatalog(catalog)
        return package
    }

    private func inspectAndExtract(archiveURL: URL) throws -> TendiesWallpaperPackage {
        let values = try? archiveURL.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
        let fileSize = Int64(values?.fileSize ?? 0)
        let hash = PlistJSONTools.sha256Hex(of: archiveURL) ?? ""
        let folderName = archiveURL.deletingPathExtension().lastPathComponent
        let extractDir = extractedRootURL.appendingPathComponent(folderName, isDirectory: true)

        if fileManager.fileExists(atPath: extractDir.path) {
            try? fileManager.removeItem(at: extractDir)
        }

        let entries = try ZipArchive.extract(archiveURL: archiveURL, to: extractDir)
        let fileEntries = entries.filter { !$0.isDirectory }
        let descriptorCount = max(
            entries.filter { $0.name.lowercased().contains("descriptors") && $0.isDirectory }.count,
            fileEntries.filter { $0.name.lowercased().hasSuffix("info.plist") || $0.name.lowercased().hasSuffix("wallpaper.plist") }.count
        )

        let imageExts = ["png", "jpg", "jpeg", "heic", "webp"]
        let previewEntry = fileEntries
            .first(where: { entry in
                let lower = entry.name.lowercased()
                return imageExts.contains(where: { lower.hasSuffix(".\($0)") }) && (lower.contains("preview") || lower.contains("thumb"))
            })
            ?? fileEntries.first(where: { entry in
                let lower = entry.name.lowercased()
                return imageExts.contains(where: { lower.hasSuffix(".\($0)") })
            })

        return TendiesWallpaperPackage(
            fileName: archiveURL.lastPathComponent,
            displayName: folderName,
            byteSize: fileSize,
            sha256: hash,
            entryCount: fileEntries.count,
            descriptorCount: descriptorCount,
            previewRelativePath: previewEntry.map { "\(folderName)/\($0.name)" },
            entriesPreview: Array(fileEntries.prefix(30).map(\.name)),
            importedAt: values?.contentModificationDate ?? Date()
        )
    }

    func previewImageURL(for package: TendiesWallpaperPackage) -> URL? {
        guard let rel = package.previewRelativePath else { return nil }
        let url = extractedRootURL.appendingPathComponent(rel)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func archiveFileURL(for package: TendiesWallpaperPackage) -> URL {
        wallpapersURL.appendingPathComponent(package.fileName)
    }

    /// Stages the real `.tendies` package in `XynxWorkspace/Wallpapers/staged_tendies.json`
    /// with backup tracking. Does NOT modify system PosterBoard from App Sandbox.
    func stageWallpaper(_ package: TendiesWallpaperPackage) throws -> BackupSnapshot? {
        var backup: BackupSnapshot?
        if fileManager.fileExists(atPath: activeDescriptorURL.path) {
            backup = try store.createBackupSnapshot(
                for: activeDescriptorURL,
                label: "Backup cấu hình hình nền trước khi chọn \(package.displayName)"
            )
        }

        let payload: [String: String] = [
            "stagedID": package.id,
            "displayName": package.displayName,
            "fileName": package.fileName,
            "sha256": package.sha256,
            "stagedAt": ISO8601DateFormatter().string(from: Date())
        ]
        let encoded = try JSONEncoder().encode(payload)
        try accessProvider.writeData(encoded, to: activeDescriptorURL)
        return backup
    }

    func clearStagedWallpaper() throws {
        if fileManager.fileExists(atPath: activeDescriptorURL.path) {
            try fileManager.removeItem(at: activeDescriptorURL)
        }
    }

    func deletePackage(_ package: TendiesWallpaperPackage) throws {
        let fileURL = wallpapersURL.appendingPathComponent(package.fileName)
        if fileManager.fileExists(atPath: fileURL.path) {
            try fileManager.removeItem(at: fileURL)
        }
        let folderName = fileURL.deletingPathExtension().lastPathComponent
        let extractDir = extractedRootURL.appendingPathComponent(folderName, isDirectory: true)
        if fileManager.fileExists(atPath: extractDir.path) {
            try? fileManager.removeItem(at: extractDir)
        }
        let remaining = loadCatalog().filter { $0.id != package.id }
        saveCatalog(remaining)
        if loadStagedWallpaperID() == package.id {
            try clearStagedWallpaper()
        }
    }

    private func saveCatalog(_ items: [TendiesWallpaperPackage]) {
        let indexURL = wallpapersURL.appendingPathComponent("catalog.json")
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }
}
