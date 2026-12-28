import Foundation

enum RespringCapability: Equatable {
    case supported
    case unavailable(reason: String)

    var isSupported: Bool {
        if case .supported = self { return true }
        return false
    }

    var shortLabel: String {
        switch self {
        case .supported: return "Hỗ trợ"
        case .unavailable: return "Không hỗ trợ trong Sandbox"
        }
    }

    var message: String {
        switch self {
        case .supported:
            return "Môi trường hiện tại cho phép gửi yêu cầu respring."
        case .unavailable(let reason):
            return reason
        }
    }
}

enum RespringExecutionResult: Equatable {
    case unavailable(reason: String)
    case reloadedInApp(message: String)
}

/// Safe respring compatibility checker and in-app state refresh handler.
/// Never pretends to restart SpringBoard when running inside standard iOS App Sandbox.
final class RespringService {
    private let accessProvider: SandboxAccessProvider
    private let compatibility: SystemCompatibilityInfo

    init(accessProvider: SandboxAccessProvider, compatibility: SystemCompatibilityInfo) {
        self.accessProvider = accessProvider
        self.compatibility = compatibility
    }

    func checkAvailability() -> RespringCapability {
        if compatibility.isSimulator {
            return .unavailable(reason: "Đang chạy trên iOS Simulator — không hỗ trợ respring SpringBoard.")
        }
        if accessProvider.capabilityLevel == .workspaceOnly {
            return .unavailable(reason: "Ứng dụng đang chạy trong iOS App Sandbox tiêu chuẩn (\(accessProvider.providerName)), không có quyền kết thúc hoặc khởi động lại SpringBoard.")
        }
        return .unavailable(reason: "Chưa cấu hình backend hệ thống có quyền respring an toàn.")
    }

    func triggerSafeRespring(inAppReload: () -> Void) -> RespringExecutionResult {
        let capability = checkAvailability()
        switch capability {
        case .unavailable(let reason):
            return .unavailable(reason: reason)
        case .supported:
            inAppReload()
            return .reloadedInApp(message: "Đã làm mới trạng thái trong ứng dụng.")
        }
    }
}
