import Foundation

struct GestaltTweakOption: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let iconName: String
    let plistKey: String
    let category: String
    let riskNote: String

    static let presets: [GestaltTweakOption] = [
        GestaltTweakOption(
            id: "dynamic_island",
            title: "Dynamic Island",
            subtitle: "Bật cờ giao diện Dynamic Island trong bản sao MobileGestalt",
            iconName: "capsule.fill",
            plistKey: "DynamicIslandEnabled",
            category: "Giao diện",
            riskNote: "Có thể ảnh hưởng căn lề thanh trạng thái trên màn hình không tương thích."
        ),
        GestaltTweakOption(
            id: "aod",
            title: "Always-On Display",
            subtitle: "Bật tùy chọn màn hình luôn bật (Always-On)",
            iconName: "moon.stars.fill",
            plistKey: "AlwaysOnDisplayEnabled",
            category: "Hiển thị",
            riskNote: "Phụ thuộc vào phần cứng OLED / hỗ trợ hệ thống."
        ),
        GestaltTweakOption(
            id: "promotion",
            title: "ProMotion UI Flag",
            subtitle: "Cờ ưu tiên giao diện tần số quét cao",
            iconName: "gauge.with.needle.fill",
            plistKey: "ProMotionUIPreferred",
            category: "Hiển thị",
            riskNote: "Chỉ có tác dụng hiển thị metadata nếu màn hình không hỗ trợ 120Hz."
        ),
        GestaltTweakOption(
            id: "camera_button",
            title: "Camera Control UI",
            subtitle: "Hiển thị tùy chọn điều khiển Camera mới",
            iconName: "camera.aperture",
            plistKey: "CameraButtonEnabled",
            category: "Hệ thống",
            riskNote: "Cần iOS hỗ trợ giao diện Camera Control."
        ),
        GestaltTweakOption(
            id: "stage_manager",
            title: "Stage Manager Flag",
            subtitle: "Bật cờ hỗ trợ đa nhiệm cửa sổ",
            iconName: "rectangle.3.group.fill",
            plistKey: "StageManagerSupported",
            category: "Đa nhiệm",
            riskNote: "Khuyến nghị kiểm tra trên iPad hoặc máy màn hình lớn."
        )
    ]
}

struct GestaltDiffEntry: Identifiable, Hashable {
    var id: String { key }
    let key: String
    let oldValue: String
    let newValue: String
}

final class MobileGestaltEditor {
    private let store: WorkspaceStore

    init(store: WorkspaceStore) {
        self.store = store
    }

    func loadExtraFlags() -> [String: Bool] {
        guard let data = try? Data(contentsOf: store.gestaltSampleURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let extra = plist["CacheExtra"] as? [String: Any] else {
            return [:]
        }

        var result: [String: Bool] = [:]
        for option in GestaltTweakOption.presets {
            result[option.plistKey] = (extra[option.plistKey] as? Bool) ?? false
        }
        return result
    }

    func computeDiff(newFlags: [String: Bool]) -> [GestaltDiffEntry] {
        let current = loadExtraFlags()
        var entries: [GestaltDiffEntry] = []
        for option in GestaltTweakOption.presets {
            let oldVal = current[option.plistKey] ?? false
            let newVal = newFlags[option.plistKey] ?? false
            if oldVal != newVal {
                entries.append(GestaltDiffEntry(
                    key: option.plistKey,
                    oldValue: oldVal ? "true" : "false",
                    newValue: newVal ? "true" : "false"
                ))
            }
        }
        return entries
    }

    func applyFlags(_ newFlags: [String: Bool]) throws -> BackupSnapshot {
        let snapshot = try store.createBackupSnapshot(
            for: store.gestaltSampleURL,
            label: "MobileGestalt backup trước khi lưu thay đổi"
        )

        let data = try Data(contentsOf: store.gestaltSampleURL)
        var plist = (try PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]) ?? [:]
        var extra = (plist["CacheExtra"] as? [String: Any]) ?? [:]

        for (key, value) in newFlags {
            extra[key] = value
        }
        plist["CacheExtra"] = extra

        let encoded = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try encoded.write(to: store.gestaltSampleURL, options: .atomic)
        return snapshot
    }

    func readRawXML() -> String {
        guard let data = try? Data(contentsOf: store.gestaltSampleURL),
              let text = String(data: data, encoding: .utf8) else {
            return "<!-- Không đọc được file MobileGestalt -->"
        }
        return text
    }
}
