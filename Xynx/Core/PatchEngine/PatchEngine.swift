import Foundation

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
            description: description.isEmpty ? "Patch tương thích cấu trúc .3105." : description,
            fields: []
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(schema)
        try data.write(to: patchDir.appendingPathComponent("settings.json"), options: .atomic)

        return loadPatch(at: patchDir)
    }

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

            if accessProvider.fileExists(at: destinationURL) {
                let snap = try store.createBackupSnapshot(
                    for: destinationURL,
                    label: "Backup trước khi áp patch \(package.name) → \(mapping.relativePath)"
                )
                backups.append(snap)
            }

            let rawSourceData = try Data(contentsOf: mapping.sourceFileURL)
            let resolvedData = substituteVariables(in: rawSourceData, values: values)

            try accessProvider.writeData(resolvedData, to: destinationURL)
            appliedCount += 1
            notes.append("[\(mapping.mode.rawValue)] \(mapping.scope.rawValue)/\(mapping.containerIdentifier)/\(mapping.relativePath)")
        }

        return PatchApplyResult(appliedFiles: appliedCount, backupSnapshots: backups, notes: notes)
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
        guard var text = String(data: data, encoding: .utf8) else {
            return data
        }
        for (key, value) in values {
            text = text.replacingOccurrences(of: "${\(key)}", with: value)
        }
        return text.data(using: .utf8) ?? data
    }
}
