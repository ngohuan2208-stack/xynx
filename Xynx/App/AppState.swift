import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    let store: WorkspaceStore
    let accessProvider: SandboxAccessProvider
    let patchEngine: PatchEngine
    let gestaltEditor: MobileGestaltEditor
    let compatibility: SystemCompatibilityInfo

    @Published var patches: [PatchPackage] = []
    @Published var backups: [BackupSnapshot] = []
    @Published var gestaltFlags: [String: Bool] = [:]
    @Published var temporaryCacheBytes: Int64 = 0
    @Published var selectedTab: Tab = .home
    @Published var statusBanner: String?

    enum Tab: Hashable {
        case home
        case tweaks
        case patches
        case files
        case settings
    }

    init() {
        let store = WorkspaceStore()
        let provider = WorkspaceOnlyAccessProvider(workspaceRoot: store.rootURL)
        self.store = store
        self.accessProvider = provider
        self.patchEngine = PatchEngine(store: store, accessProvider: provider)
        self.gestaltEditor = MobileGestaltEditor(store: store)
        self.compatibility = SystemCompatibilityInfo.current()
        refreshAll()
    }

    func refreshAll() {
        patches = patchEngine.loadAllPatches()
        backups = store.loadBackups()
        gestaltFlags = gestaltEditor.loadExtraFlags()
        temporaryCacheBytes = store.calculateTemporaryCacheSize()
    }

    func showBanner(_ message: String) {
        statusBanner = message
    }

    func createPatch(name: String, author: String, description: String) {
        do {
            let pkg = try patchEngine.createPatchWorkspace(name: name, author: author, description: description)
            refreshAll()
            showBanner("Đã tạo patch \"\(pkg.name)\" tại XynxWorkspace/Patches.")
        } catch {
            showBanner("Không thể tạo patch: \(error.localizedDescription)")
        }
    }

    func applyPatch(_ package: PatchPackage, values: [String: String]) {
        do {
            let result = try patchEngine.applyPatch(package, values: values)
            refreshAll()
            showBanner("Đã áp dụng \(result.appliedFiles) file (đã sao lưu \(result.backupSnapshots.count) bản gốc).")
        } catch {
            showBanner("Lỗi áp dụng patch: \(error.localizedDescription)")
        }
    }

    func saveGestaltFlags(_ newFlags: [String: Bool]) {
        do {
            let snapshot = try gestaltEditor.applyFlags(newFlags)
            refreshAll()
            showBanner("Đã lưu MobileGestalt (backup: \(snapshot.label)).")
        } catch {
            showBanner("Lỗi lưu MobileGestalt: \(error.localizedDescription)")
        }
    }

    func restoreGestaltBackup(_ snapshot: BackupSnapshot) {
        do {
            try store.restoreBackup(snapshot, to: store.gestaltSampleURL)
            refreshAll()
            showBanner("Đã khôi phục MobileGestalt từ bản sao lưu.")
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
        showBanner("Đã dọn bộ nhớ tạm: \(formatted).")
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
}
