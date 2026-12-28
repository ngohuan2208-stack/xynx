import Foundation

enum PatchEngineError: LocalizedError {
    case invalidPackage(String)
    case encryptedArchive

    var errorDescription: String? {
        switch self {
        case .invalidPackage(let reason):
            return "Gói .3105 không hợp lệ: \(reason)"
        case .encryptedArchive:
            return "Gói .3105 có mã hóa mật khẩu. Trình giải nén ZIP tích hợp hiện hỗ trợ tệp không đặt mật khẩu."
        }
    }
}

final class PatchEngine {
    private let fileManager = FileManager.default
    private let store: WorkspaceStore
    private let accessProvider: SandboxAccessProvider

    init(store: WorkspaceStore, accessProvider: SandboxAccessProvider) {
        self.store = store
        self.accessProvider = accessProvider
    }

    func loadAllPatches() -> [PatchPackage] {
        guard let dirs = try? fileManager.contentsOfDirectory(
            at: store.patchesURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return dirs.compactMap { url in
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { return nil }
            return loadPatch(at: url)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func loadPatch(at directoryURL: URL) -> PatchPackage {
        let settingsURL = directoryURL.appendingPathComponent("settings.json")
        let settings: PatchSettingsSchema
        if let data = try? Data(contentsOf: settingsURL),
           let decoded = try? JSONDecoder().decode(PatchSettingsSchema.self, from: data) {
            settings = decoded
        } else {
            settings = PatchSettingsSchema(name: directoryURL.lastPathComponent)
        }

        var mappings: [PatchTargetMapping] = []
        mappings.append(contentsOf: scanMappings(in: directoryURL, scope: .application))
        mappings.append(contentsOf: scanMappings(in: directoryURL, scope: .appGroup))

        return PatchPackage(
            directoryURL: directoryURL,
            name: settings.name ?? directoryURL.lastPathComponent,
            settings: settings,
            mappings: mappings
        )
    }

    /// Actually unzips a real `.3105` archive into `XynxWorkspace/Patches/<name>/`.
    func importPatchArchive(from sourceURL: URL) throws -> PatchPackage {
        let needsStop = sourceURL.startAccessingSecurityScopedResource()
        defer { if needsStop { sourceURL.stopAccessingSecurityScopedResource() } }

        let tempCopy = fileManager.temporaryDirectory.appendingPathComponent("\(UUID().uuidString)-\(sourceURL.lastPathComponent)")
        defer { try? fileManager.removeItem(at: tempCopy) }
        try fileManager.copyItem(at: sourceURL, to: tempCopy)

        if ZipArchive.hasEncryptedEntries(at: tempCopy) {
            throw PatchEngineError.encryptedArchive
        }

        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        let sanitized = baseName.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        let destinationURL = store.patchesURL.appendingPathComponent(sanitized.isEmpty ? "ImportedPatch" : sanitized, isDirectory: true)

        let stagingURL = fileManager.temporaryDirectory.appendingPathComponent("xynx-stage-\(UUID().uuidString)", isDirectory: true)
        defer { try? fileManager.removeItem(at: stagingURL) }

        let entries = try ZipArchive.extract(archiveURL: tempCopy, to: stagingURL)
        guard !entries.isEmpty else {
            throw PatchEngineError.invalidPackage("Tệp nén rỗng.")
        }

        // Handle archives wrapped in a single top-level folder
        let extractedRoot = unwrapSingleRootFolderIfNeeded(stagingURL)

        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        try fileManager.moveItem(at: extractedRoot, to: destinationURL)

        return loadPatch(at: destinationURL)
    }

    func createPatchWorkspace(name: String, author: String, description: String) throws -> PatchPackage {
        let sanitized = name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
        let folderName = sanitized.isEmpty ? "Patch-\(Int(Date().timeIntervalSince1970))" : sanitized
        let patchDir = store.patchesURL.appendingPathComponent(folderName, isDirectory: true)

        try fileManager.createDirectory(at: patchDir.appendingPathComponent("Application", isDirectory: true), withIntermediateDirectories: true)
        try fileManager.createDirectory(at: patchDir.appendingPathComponent("AppGroup", isDirectory: true), withIntermediateDirectories: true)

        let schema = PatchSettingsSchema(
            schemaVersion: 1,
            name: folderName,
            author: author.isEmpty ? "Xynx User" : author,
            description: description.isEmpty ? "Workspace patch .3105." : description,
            fields: []
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(schema)
        try data.write(to: patchDir.appendingPathComponent("settings.json"), options: .atomic)

        return loadPatch(at: patchDir)
    }

    func deletePatch(_ package: PatchPackage) throws {
        if fileManager.fileExists(atPath: package.directoryURL.path) {
            try fileManager.removeItem(at: package.directoryURL)
        }
    }

    /// Applies patch files into the active `SandboxAccessProvider` container paths
    /// with real plist/JSON deep merge and automatic backup before overwriting.
    func applyPatch(_ package: PatchPackage, values: [String: String]) throws -> PatchApplyResult {
        var appliedCount = 0
        var backups: [BackupSnapshot] = []
        var notes: [String] = []

        for mapping in package.mappings {
            let targetBase = store.containersURL
                .appendingPathComponent(mapping.scope.rawValue, isDirectory: true)
                .appendingPathComponent(mapping.containerIdentifier, isDirectory: true)
            let container = ContainerDescriptor(
                kind: mapping.scope,
                identifier: mapping.containerIdentifier,
                displayName: mapping.containerIdentifier,
                rootURL: targetBase
            )
            let destinationURL = accessProvider.resolveFileURL(in: container, relativePath: mapping.relativePath)

            let rawSourceData = try Data(contentsOf: mapping.sourceFileURL)
            let resolvedSourceData = substituteVariables(in: rawSourceData, values: values)

            let finalData: Data
            if accessProvider.fileExists(at: destinationURL) {
                let snap = try store.createBackupSnapshot(
                    for: destinationURL,
                    label: "Backup trước khi áp patch \(package.name) → \(mapping.relativePath)"
                )
                backups.append(snap)

                let existingData = try accessProvider.readData(from: destinationURL)
                switch mapping.mode {
                case .mergePlist:
                    finalData = (try? PlistJSONTools.mergePlist(baseData: existingData, patchData: resolvedSourceData)) ?? resolvedSourceData
                case .mergeJSON:
                    finalData = (try? PlistJSONTools.mergeJSON(baseData: existingData, patchData: resolvedSourceData)) ?? resolvedSourceData
                case .replaceFile:
                    finalData = resolvedSourceData
                }
            } else {
                finalData = resolvedSourceData
            }

            try accessProvider.writeData(finalData, to: destinationURL)
            appliedCount += 1
            notes.append("[\(mapping.mode.rawValue)] \(mapping.scope.rawValue)/\(mapping.containerIdentifier)/\(mapping.relativePath)")
        }

        return PatchApplyResult(appliedFiles: appliedCount, backupSnapshots: backups, notes: notes)
    }

    private func unwrapSingleRootFolderIfNeeded(_ stagingURL: URL) -> URL {
        guard let children = try? fileManager.contentsOfDirectory(
            at: stagingURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return stagingURL
        }
        if children.count == 1,
           let only = children.first,
           (try? only.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            let hasSettings = fileManager.fileExists(atPath: only.appendingPathComponent("settings.json").path)
            let hasApp = fileManager.fileExists(atPath: only.appendingPathComponent("Application").path)
            let hasGroup = fileManager.fileExists(atPath: only.appendingPathComponent("AppGroup").path)
            if hasSettings || hasApp || hasGroup {
                return only
            }
        }
        return stagingURL
    }

    private func scanMappings(in patchURL: URL, scope: ContainerDescriptor.Kind) -> [PatchTargetMapping] {
        let scopeURL = patchURL.appendingPathComponent(scope.rawValue, isDirectory: true)
        guard let idDirs = try? fileManager.contentsOfDirectory(
            at: scopeURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var results: [PatchTargetMapping] = []
        for idDir in idDirs {
            let isDir = (try? idDir.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { continue }
            let identifier = idDir.lastPathComponent

            guard let enumerator = fileManager.enumerator(
                at: idDir,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for case let fileURL as URL in enumerator {
                let isRegular = (try? fileURL.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) ?? false
                guard isRegular else { continue }
                let relative = fileURL.path.replacingOccurrences(of: idDir.path + "/", with: "")
                let ext = fileURL.pathExtension.lowercased()
                let defaultMode: PatchTargetMapping.Mode
                if ext == "plist" {
                    defaultMode = .mergePlist
                } else if ext == "json" {
                    defaultMode = .mergeJSON
                } else {
                    defaultMode = .replaceFile
                }

                results.append(PatchTargetMapping(
                    scope: scope,
                    containerIdentifier: identifier,
                    relativePath: relative,
                    sourceFileURL: fileURL,
                    mode: defaultMode
                ))
            }
        }

        return results.sorted { $0.id < $1.id }
    }

    private func substituteVariables(in data: Data, values: [String: String]) -> Data {
        guard !values.isEmpty, var text = String(data: data, encoding: .utf8) else {
            return data
        }
        for (key, value) in values {
            text = text.replacingOccurrences(of: "${\(key)}", with: value)
        }
        return text.data(using: .utf8) ?? data
    }
}
