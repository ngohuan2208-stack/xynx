import Foundation

/// Metadata describing a `.tendies` PosterBoard-style wallpaper package.
struct TendiesWallpaperPackage: Identifiable, Codable, Hashable {
    var id: String { fileName }
    let fileName: String
    let displayName: String
    let author: String
    let description: String
    let previewAssetName: String?
    let descriptorCount: Int
    let byteSize: Int64
    let importedAt: Date
    let isBuiltInSample: Bool

    var formattedSize: String {
        if byteSize <= 0 { return "Gói mẫu" }
        return ByteCountFormatter.string(fromByteCount: byteSize, countStyle: .file)
    }
}

/// Manages importing, validating, backing up, applying, and removing `.tendies` wallpaper files.
final class TendiesWallpaperManager {
    private let fileManager = FileManager.default
    private let store: WorkspaceStore
    private let accessProvider: SandboxAccessProvider

    let wallpapersURL: URL
    let activeDescriptorURL: URL

    init(store: WorkspaceStore, accessProvider: SandboxAccessProvider) {
        self.store = store
        self.accessProvider = accessProvider
        self.wallpapersURL = store.rootURL.appendingPathComponent("Wallpapers", isDirectory: true)
        self.activeDescriptorURL = wallpapersURL.appendingPathComponent("active_tendies.json")

        try? fileManager.createDirectory(at: wallpapersURL, withIntermediateDirectories: true)
        seedSamplePackagesIfNeeded()
    }

    private func seedSamplePackagesIfNeeded() {
        let indexURL = wallpapersURL.appendingPathComponent("catalog.json")
        guard !fileManager.fileExists(atPath: indexURL.path) else { return }

        let samples: [TendiesWallpaperPackage] = [
            TendiesWallpaperPackage(
                fileName: "ObsidianFlow.tendies",
                displayName: "Obsidian Flow",
                author: "Xynx Studio",
                description: "Dải lụa kính lỏng cyan–sapphire trên nền đen sâu, tối ưu độ tương phản cho đồng hồ màn hình khóa.",
                previewAssetName: "WallpaperObsidian",
                descriptorCount: 2,
                byteSize: 0,
                importedAt: Date(),
                isBuiltInSample: true
            ),
            TendiesWallpaperPackage(
                fileName: "AuroraGlass.tendies",
                displayName: "Aurora Glass",
                author: "Xynx Studio",
                description: "Sóng cực quang xanh ngọc – tím khói mềm mại theo phong cách kính mờ tối giản.",
                previewAssetName: "WallpaperAurora",
                descriptorCount: 2,
                byteSize: 0,
                importedAt: Date(),
                isBuiltInSample: true
            )
        ]
        saveCatalog(samples)
    }

    func loadCatalog() -> [TendiesWallpaperPackage] {
        var items: [TendiesWallpaperPackage] = []

        // Load built-in / indexed catalog metadata
        let indexURL = wallpapersURL.appendingPathComponent("catalog.json")
        if let data = try? Data(contentsOf: indexURL),
           let decoded = try? JSONDecoder().decode([TendiesWallpaperPackage].self, from: data) {
            items.append(contentsOf: decoded)
        }

        // Also discover any raw `.tendies` files placed directly in XynxWorkspace/Wallpapers/
        let knownNames = Set(items.map(\.fileName))
        if let urls = try? fileManager.contentsOfDirectory(
            at: wallpapersURL,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) {
            for url in urls where url.pathExtension.lowercased() == "tendies" {
                let name = url.lastPathComponent
                guard !knownNames.contains(name) else { continue }
                let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
                items.append(
                    TendiesWallpaperPackage(
                        fileName: name,
                        displayName: url.deletingPathExtension().lastPathComponent,
                        author: "Tệp đã nhập",
                        description: "Gói hình nền .tendies được nhập từ ứng dụng Tệp hoặc chia sẻ trực tiếp.",
                        previewAssetName: nil,
                        descriptorCount: 1,
                        byteSize: Int64(values?.fileSize ?? 0),
                        importedAt: values?.contentModificationDate ?? Date(),
                        isBuiltInSample: false
                    )
                )
            }
        }

        return items.sorted { lhs, rhs in
            if lhs.isBuiltInSample != rhs.isBuiltInSample { return !lhs.isBuiltInSample && rhs.isBuiltInSample }
            return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
        }
    }

    func loadActiveWallpaperID() -> String? {
        guard let data = try? Data(contentsOf: activeDescriptorURL),
              let dict = try? JSONDecoder().decode([String: String].self, from: data) else {
            return nil
        }
        return dict["activeID"]
    }

    func importTendiesFile(from sourceURL: URL) throws -> TendiesWallpaperPackage {
        let needsStop = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if needsStop { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let fileName = sourceURL.lastPathComponent.lowercased().hasSuffix(".tendies")
            ? sourceURL.lastPathComponent
            : "\(sourceURL.deletingPathExtension().lastPathComponent).tendies"
        let destinationURL = wallpapersURL.appendingPathComponent(fileName)

        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        try fileManager.copyItem(at: sourceURL, to: destinationURL)

        let values = try? destinationURL.resourceValues(forKeys: [.fileSizeKey])
        let package = TendiesWallpaperPackage(
            fileName: fileName,
            displayName: sourceURL.deletingPathExtension().lastPathComponent,
            author: "Tệp đã nhập",
            description: "Đã sao chép vào XynxWorkspace/Wallpapers/\(fileName).",
            previewAssetName: nil,
            descriptorCount: 1,
            byteSize: Int64(values?.fileSize ?? 0),
            importedAt: Date(),
            isBuiltInSample: false
        )

        var catalog = loadCatalog().filter { $0.fileName != fileName }
        catalog.insert(package, at: 0)
        saveCatalog(catalog)
        return package
    }

    func applyWallpaper(_ package: TendiesWallpaperPackage) throws -> BackupSnapshot? {
        var backup: BackupSnapshot?
        if fileManager.fileExists(atPath: activeDescriptorURL.path) {
            backup = try store.createBackupSnapshot(
                for: activeDescriptorURL,
                label: "Backup hình nền trước khi áp dụng \(package.displayName)"
            )
        }

        let payload: [String: String] = [
            "activeID": package.id,
            "displayName": package.displayName,
            "fileName": package.fileName,
            "provider": accessProvider.providerName,
            "appliedAt": ISO8601DateFormatter().string(from: Date())
        ]
        let encoded = try JSONEncoder().encode(payload)
        try accessProvider.writeData(encoded, to: activeDescriptorURL)
        return backup
    }

    func removeActiveWallpaper() throws {
        if fileManager.fileExists(atPath: activeDescriptorURL.path) {
            try fileManager.removeItem(at: activeDescriptorURL)
        }
    }

    func deletePackage(_ package: TendiesWallpaperPackage) throws {
        let fileURL = wallpapersURL.appendingPathComponent(package.fileName)
        if fileManager.fileExists(atPath: fileURL.path) {
            try fileManager.removeItem(at: fileURL)
        }
        let remaining = loadCatalog().filter { $0.id != package.id }
        saveCatalog(remaining)
        if loadActiveWallpaperID() == package.id {
            try removeActiveWallpaper()
        }
    }

    private func saveCatalog(_ items: [TendiesWallpaperPackage]) {
        let indexURL = wallpapersURL.appendingPathComponent("catalog.json")
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }
}
