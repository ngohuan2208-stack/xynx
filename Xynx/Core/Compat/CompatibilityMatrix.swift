import Foundation
import UIKit

enum CompatibilityStatus: String, Codable {
    case supported = "Hỗ trợ thật"
    case referenceOnly = "Chỉ tham khảo"
    case limited = "Bị giới hạn"
    case unsupported = "Không hỗ trợ"

    var iconName: String {
        switch self {
        case .supported: return "checkmark.circle.fill"
        case .referenceOnly: return "info.circle.fill"
        case .limited: return "exclamationmark.triangle.fill"
        case .unsupported: return "xmark.octagon.fill"
        }
    }
}

struct CompatibilityCheckItem: Identifiable, Hashable, Codable {
    let id: String
    let title: String
    let status: CompatibilityStatus
    let detail: String
    let technicalReason: String
}

/// Evaluates real device and sandbox capabilities without probing private APIs or running exploits.
enum CompatibilityEvaluator {
    static func evaluate(
        info: SystemCompatibilityInfo,
        accessProvider: SandboxAccessProvider
    ) -> [CompatibilityCheckItem] {
        let supportsAltIcon = UIApplication.shared.supportsAlternateIcons
        let isSandboxOnly = accessProvider.capabilityLevel == .workspaceOnly

        return [
            CompatibilityCheckItem(
                id: "zip_crc",
                title: "Giải nén ZIP / .3105 / .tendies + CRC-32",
                status: .supported,
                detail: "Chạy thật bằng zlib tích hợp sẵn của iOS SDK.",
                technicalReason: "Không cần quyền hệ thống; đọc Central Directory, chặn Zip-Slip và kiểm tra CRC-32."
            ),
            CompatibilityCheckItem(
                id: "plist_json",
                title: "Sửa, trộn & chuyển đổi Plist / JSON",
                status: .supported,
                detail: "Hỗ trợ XML ↔ Binary plist, kiểm tra cú pháp, pretty-print JSON.",
                technicalReason: "Dùng PropertyListSerialization & JSONSerialization chính thức trong App Sandbox."
            ),
            CompatibilityCheckItem(
                id: "backup_sha256",
                title: "Sao lưu & Khôi phục kèm SHA-256",
                status: .supported,
                detail: "Tự động lưu bản gốc vào XynxWorkspace/Backups trước khi ghi.",
                technicalReason: "Dùng CryptoKit SHA-256 và khóa đồng bộ NSLock."
            ),
            CompatibilityCheckItem(
                id: "alt_icon",
                title: "Đổi icon của chính Xynx",
                status: supportsAltIcon ? .limited : .unsupported,
                detail: supportsAltIcon
                    ? "Thiết bị hỗ trợ API đổi icon thay thế cho riêng Xynx."
                    : "Thiết bị hiện không báo hỗ trợ alternate icons.",
                technicalReason: "UIApplication.supportsAlternateIcons = \(supportsAltIcon). Không đổi được icon app hệ thống khác."
            ),
            CompatibilityCheckItem(
                id: "hotd0g_version_ref",
                title: "Tham khảo phiên bản kiểu hotd0g (chỉ đọc)",
                status: .referenceOnly,
                detail: info.isInDocumentedHotd0gVersionRange
                    ? "iOS \(info.osVersion) (\(info.buildNumber)) nằm trong khoảng tài liệu công khai (15.0–27.3)."
                    : "iOS \(info.osVersion) (\(info.buildNumber)) nằm ngoài khoảng tài liệu công khai (15.0–27.3).",
                technicalReason: "Chỉ so sánh phiên bản hệ điều hành chỉ đọc. Bản Xynx này KHÔNG tích hợp hay chạy bất kỳ mã khai thác nào."
            ),
            CompatibilityCheckItem(
                id: "mobilegestalt_system",
                title: "Ghi trực tiếp MobileGestalt hệ thống",
                status: isSandboxOnly ? .unsupported : .limited,
                detail: "Chỉ chỉnh sửa tệp plist do người dùng nhập vào workspace.",
                technicalReason: isSandboxOnly
                    ? "Bị chặn bởi iOS App Sandbox; không có quyền ghi vào đường dẫn hệ thống."
                    : "Phụ thuộc quyền của provider đang hoạt động."
            ),
            CompatibilityCheckItem(
                id: "posterboard_system",
                title: "Áp dụng trực tiếp .tendies vào PosterBoard",
                status: isSandboxOnly ? .unsupported : .limited,
                detail: "Chỉ giải nén, xem trước ảnh thật và kiểm tra SHA-256 trong workspace.",
                technicalReason: isSandboxOnly
                    ? "Bị chặn bởi iOS App Sandbox; không có quyền ghi container của PosterBoard."
                    : "Phụ thuộc quyền của provider đang hoạt động."
            ),
            CompatibilityCheckItem(
                id: "springboard_respring",
                title: "Respring SpringBoard toàn máy",
                status: isSandboxOnly ? .unsupported : .limited,
                detail: "Chỉ hỗ trợ tải lại dữ liệu/trạng thái nội bộ trong Xynx.",
                technicalReason: isSandboxOnly
                    ? "Ứng dụng trong App Sandbox không có quyền kết thúc tiến trình SpringBoard."
                    : "Cần môi trường hệ thống có quyền phù hợp."
            )
        ]
    }

    static func buildDiagnosticsJSON(
        info: SystemCompatibilityInfo,
        accessProvider: SandboxAccessProvider,
        items: [CompatibilityCheckItem],
        storage: WorkspaceStorageBreakdown
    ) -> String {
        let payload: [String: Any] = [
            "app": "Xynx",
            "version": "0.4.0",
            "generatedAt": ISO8601DateFormatter().string(from: Date()),
            "device": [
                "osName": info.osName,
                "osVersion": info.osVersion,
                "buildNumber": info.buildNumber,
                "model": info.deviceModel,
                "isSimulator": info.isSimulator,
                "memory": info.formattedMemory,
                "freeDisk": info.formattedFreeDisk,
                "totalDisk": info.formattedTotalDisk
            ],
            "accessProvider": [
                "name": accessProvider.providerName,
                "level": accessProvider.capabilityLevel.rawValue,
                "summary": accessProvider.statusSummary
            ],
            "storageBytes": [
                "patches": storage.patchesBytes,
                "wallpapers": storage.wallpapersBytes,
                "containers": storage.containersBytes,
                "tweaks": storage.tweaksBytes,
                "backups": storage.backupsBytes,
                "tempCache": storage.tempCacheBytes
            ],
            "checks": items.map { item in
                [
                    "id": item.id,
                    "title": item.title,
                    "status": item.status.rawValue,
                    "detail": item.detail,
                    "technicalReason": item.technicalReason
                ]
            }
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }
}
