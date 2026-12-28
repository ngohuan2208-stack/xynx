import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    let store: WorkspaceStore
    let accessProvider: SandboxAccessProvider
    let patchEngine: PatchEngine
    let gestaltEditor: MobileGestaltEditor
    let wallpaperManager: TendiesWallpaperManager
    let respringService: RespringService
    let compatibility: SystemCompatibilityInfo

    @Published var patches: [PatchPackage] = []
    @Published var wallpapers: [TendiesWallpaperPackage] = []
    @Published var stagedWallpaperID: String?
    @Published var backups: [BackupSnapshot] = []
    @Published var gestaltEntries: [GestaltKeyEntry] = []
    @Published var gestaltBoolFlags: [String: Bool] = [:]
    @Published var compatibilityChecks: [CompatibilityCheckItem] = []
    @Published var storageBreakdown: WorkspaceStorageBreakdown = WorkspaceStorageBreakdown(
        patchesBytes: 0, wallpapersBytes: 0, containersBytes: 0, tweaksBytes: 0, backupsBytes: 0, tempCacheBytes: 0
    )
    @Published var temporaryCacheBytes: Int64 = 0
    @Published var workspaceBytes: Int64 = 0
    @Published var selectedTab: Tab = .home
    @Published var statusBanner: String?

    enum Tab: Hashable {
        case home
        case wallpapers
        case tweaks
        case patches
        case files
    }

    init() {
        let store = WorkspaceStore()
        let provider = WorkspaceOnlyAccessProvider(workspaceRoot: store.rootURL)
        let info = SystemCompatibilityInfo.current()
        self.store = store
        self.accessProvider = provider
        self.patchEngine = PatchEngine(store: store, accessProvider: provider)
        self.gestaltEditor = MobileGestaltEditor(store: store)
        self.wallpaperManager = TendiesWallpaperManager(store: store, accessProvider: provider)
        self.respringService = RespringService(accessProvider: provider, compatibility: info)
        self.compatibility = info
        refreshAll()
    }

    var diagnosticsReportJSON: String {
        CompatibilityEvaluator.buildDiagnosticsJSON(
            info: compatibility,
            accessProvider: accessProvider,
            items: compatibilityChecks,
            storage: storageBreakdown
        )
    }

    func refreshAll() {
        patches = patchEngine.loadAllPatches()
        wallpapers = wallpaperManager.loadCatalog()
        stagedWallpaperID = wallpaperManager.loadStagedWallpaperID()
        backups = store.loadBackups()
        gestaltEntries = gestaltEditor.loadAllEntries()
        gestaltBoolFlags = gestaltEditor.loadBoolFlags()
        compatibilityChecks = CompatibilityEvaluator.evaluate(info: compatibility, accessProvider: accessProvider)
        storageBreakdown = store.storageBreakdown()
        temporaryCacheBytes = storageBreakdown.tempCacheBytes
        workspaceBytes = storageBreakdown.totalWorkspaceBytes
    }

    func showBanner(_ message: String) {
        statusBanner = message
    }

    // MARK: - Patch (.3105)

    func importPatchArchive(from url: URL) {
        do {
            let pkg = try patchEngine.importPatchArchive(from: url)
            refreshAll()
            selectedTab = .patches
            showBanner("Đã giải nén và nhập gói .3105 \"\(pkg.name)\" (\(pkg.mappings.count) tệp ánh xạ).")
        } catch {
            showBanner("Không thể nhập .3105: \(error.localizedDescription)")
        }
    }

    func createPatch(name: String, author: String, description: String) {
        do {
            let pkg = try patchEngine.createPatchWorkspace(name: name, author: author, description: description)
            refreshAll()
            showBanner("Đã tạo workspace patch \"\(pkg.name)\" tại XynxWorkspace/Patches.")
        } catch {
            showBanner("Không thể tạo patch: \(error.localizedDescription)")
        }
    }

    func deletePatch(_ package: PatchPackage) {
        do {
            try patchEngine.deletePatch(package)
            refreshAll()
            showBanner("Đã xóa patch \"\(package.name)\".")
        } catch {
            showBanner("Không thể xóa patch: \(error.localizedDescription)")
        }
    }

    func applyPatch(_ package: PatchPackage, values: [String: String]) {
        do {
            let result = try patchEngine.applyPatch(package, values: values)
            refreshAll()
            showBanner("Đã áp dụng thật \(result.appliedFiles) tệp vào XynxWorkspace/Containers (sao lưu \(result.backupSnapshots.count) bản gốc).")
        } catch {
            showBanner("Lỗi áp dụng patch: \(error.localizedDescription)")
        }
    }

    // MARK: - Wallpapers (.tendies)

    func importTendies(from url: URL) {
        do {
            let pkg = try wallpaperManager.importTendiesFile(from: url)
            refreshAll()
            selectedTab = .wallpapers
            showBanner("Đã giải nén \"\(pkg.displayName)\" (\(pkg.entryCount) tệp, SHA-256: \(pkg.shortHash)…).")
        } catch {
            showBanner("Không thể nhập tệp .tendies: \(error.localizedDescription)")
        }
    }

    func stageWallpaper(_ package: TendiesWallpaperPackage) {
        do {
            _ = try wallpaperManager.stageWallpaper(package)
            refreshAll()
            showBanner("Đã chọn gói \"\(package.displayName)\" trong workspace. Lưu ý: App Sandbox không có quyền ghi thẳng vào PosterBoard hệ thống.")
        } catch {
            showBanner("Lỗi lưu trạng thái hình nền: \(error.localizedDescription)")
        }
    }

    func clearStagedWallpaper() {
        do {
            try wallpaperManager.clearStagedWallpaper()
            refreshAll()
            showBanner("Đã bỏ chọn hình nền trong workspace.")
        } catch {
            showBanner("Không thể bỏ chọn: \(error.localizedDescription)")
        }
    }

    func deleteWallpaper(_ package: TendiesWallpaperPackage) {
        do {
            try wallpaperManager.deletePackage(package)
            refreshAll()
            showBanner("Đã xóa gói \"\(package.displayName)\" và dữ liệu đã giải nén.")
        } catch {
            showBanner("Không thể xóa gói hình nền: \(error.localizedDescription)")
        }
    }

    // MARK: - MobileGestalt

    func importMobileGestalt(from url: URL) {
        do {
            _ = try store.importMobileGestalt(from: url)
            refreshAll()
            selectedTab = .tweaks
            showBanner("Đã nhập tệp MobileGestalt hợp lệ (\(gestaltEntries.count) khóa đọc được).")
        } catch {
            showBanner("Tệp plist không hợp lệ: \(error.localizedDescription)")
        }
    }

    func saveGestaltFlags(_ newFlags: [String: Bool], asBinary: Bool) {
        do {
            let snapshot = try gestaltEditor.applyBoolFlags(newFlags, saveAsBinary: asBinary)
            refreshAll()
            showBanner("Đã ghi tệp MobileGestalt (\(asBinary ? "Binary" : "XML")) và tạo backup \(snapshot.sha256?.prefix(8) ?? "").")
        } catch {
            showBanner("Lỗi lưu MobileGestalt: \(error.localizedDescription)")
        }
    }

    func setGestaltExtraValue(key: String, type: GestaltValueType, rawValue: String, asBinary: Bool) {
        do {
            let snapshot = try gestaltEditor.setExtraValue(key: key, type: type, rawValue: rawValue, saveAsBinary: asBinary)
            refreshAll()
            showBanner("Đã cập nhật khóa \"\(key)\" (\(type.rawValue)) — backup: \(snapshot.sha256?.prefix(8) ?? "").")
        } catch {
            showBanner("Không thể lưu khóa: \(error.localizedDescription)")
        }
    }

    func deleteGestaltExtraKey(_ key: String, asBinary: Bool) {
        do {
            _ = try gestaltEditor.deleteExtraKey(key, saveAsBinary: asBinary)
            refreshAll()
            showBanner("Đã xóa khóa \"\(key)\" (bản cũ đã được sao lưu).")
        } catch {
            showBanner("Không thể xóa khóa: \(error.localizedDescription)")
        }
    }

    // MARK: - Backups & System Actions

    func restoreBackup(_ snapshot: BackupSnapshot) {
        do {
            let restored = try store.restoreBackup(snapshot)
            refreshAll()
            showBanner("Đã khôi phục tệp tại \(store.relativePath(for: restored)).")
        } catch {
            showBanner("Không thể khôi phục: \(error.localizedDescription)")
        }
    }

    func deleteBackup(_ snapshot: BackupSnapshot) {
        store.deleteBackup(snapshot)
        refreshAll()
    }

    func clearCache() {
        let removed = store.clearTemporaryCache()
        refreshAll()
        let formatted = ByteCountFormatter.string(fromByteCount: removed, countStyle: .file)
        showBanner("Đã dọn bộ nhớ tạm của app: \(formatted).")
    }

    func triggerSafeRespringCheck() {
        let result = respringService.triggerSafeRespring { [weak self] in
            self?.refreshAll()
        }
        switch result {
        case .unavailable(let reason):
            showBanner("Respring hệ thống không khả dụng: \(reason)")
        case .reloadedInApp(let message):
            showBanner(message)
        }
    }

    func reloadAppState() {
        refreshAll()
        showBanner("Đã tải lại toàn bộ dữ liệu, dung lượng và kiểm tra tương thích trong Xynx.")
    }
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: Double
        if cleaned.count == 6 {
            r = Double((int >> 16) & 0xFF) / 255.0
            g = Double((int >> 8) & 0xFF) / 255.0
            b = Double(int & 0xFF) / 255.0
        } else {
            r = 0.13; g = 0.83; b = 0.93
        }
        self.init(red: r, green: g, blue: b)
    }

    static let xynxBackground = Color(hex: "#090B12")
    static let xynxCard = Color(hex: "#121624")
    static let xynxAccent = Color(hex: "#22D3EE")
    static let xynxSecondary = Color(hex: "#6366F1")
    static let xynxEmerald = Color(hex: "#34D399")
    static let xynxMagenta = Color(hex: "#EC4899")
}
