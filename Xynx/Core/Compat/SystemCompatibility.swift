import Foundation
import UIKit

enum AccessCapabilityLevel: String, Codable, CaseIterable {
    case workspaceOnly = "workspace_only"
    case bridgedContainer = "bridged_container"

    var displayTitle: String {
        switch self {
        case .workspaceOnly:
            return "App Sandbox"
        case .bridgedContainer:
            return "Bridge mở rộng"
        }
    }
}

struct ContainerDescriptor: Identifiable, Hashable, Codable {
    enum Kind: String, Codable {
        case application = "Application"
        case appGroup = "AppGroup"
    }

    var id: String { "\(kind.rawValue):\(identifier)" }
    let kind: Kind
    let identifier: String
    let displayName: String
    let rootURL: URL
}

protocol SandboxAccessProvider {
    var providerName: String { get }
    var capabilityLevel: AccessCapabilityLevel { get }
    var statusSummary: String { get }

    func listContainers(kind: ContainerDescriptor.Kind) -> [ContainerDescriptor]
    func resolveFileURL(in container: ContainerDescriptor, relativePath: String) -> URL
    func fileExists(at url: URL) -> Bool
    func readData(from url: URL) throws -> Data
    func writeData(_ data: Data, to url: URL) throws
    func deleteItem(at url: URL) throws
}

final class WorkspaceOnlyAccessProvider: SandboxAccessProvider {
    let providerName: String = "iOS App Sandbox"
    let capabilityLevel: AccessCapabilityLevel = .workspaceOnly
    let statusSummary: String = "Ứng dụng chỉ có quyền đọc/ghi thật trong thư mục Documents/XynxWorkspace (không có quyền truy cập container hệ thống hay SpringBoard)."

    private let workspaceRoot: URL
    private let fileManager = FileManager.default

    init(workspaceRoot: URL) {
        self.workspaceRoot = workspaceRoot
    }

    func listContainers(kind: ContainerDescriptor.Kind) -> [ContainerDescriptor] {
        let baseURL = workspaceRoot
            .appendingPathComponent("Containers", isDirectory: true)
            .appendingPathComponent(kind.rawValue, isDirectory: true)

        guard let entries = try? fileManager.contentsOfDirectory(
            at: baseURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return entries.compactMap { url in
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            guard isDir else { return nil }
            let identifier = url.lastPathComponent
            let name = identifier.split(separator: ".").last.map(String.init) ?? identifier
            return ContainerDescriptor(
                kind: kind,
                identifier: identifier,
                displayName: name.capitalized,
                rootURL: url
            )
        }
        .sorted { $0.identifier.localizedCaseInsensitiveCompare($1.identifier) == .orderedAscending }
    }

    func resolveFileURL(in container: ContainerDescriptor, relativePath: String) -> URL {
        let cleaned = relativePath
            .split(separator: "/")
            .filter { !$0.isEmpty && $0 != "." && $0 != ".." }
            .joined(separator: "/")
        return container.rootURL.appendingPathComponent(cleaned)
    }

    func fileExists(at url: URL) -> Bool {
        fileManager.fileExists(atPath: url.path)
    }

    func readData(from url: URL) throws -> Data {
        try Data(contentsOf: url)
    }

    func writeData(_ data: Data, to url: URL) throws {
        let parent = url.deletingLastPathComponent()
        try fileManager.createDirectory(at: parent, withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }

    func deleteItem(at url: URL) throws {
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }
}

/// Real device metrics & read-only iOS version-range reference check.
struct SystemCompatibilityInfo: Equatable {
    let osName: String
    let osVersion: String
    let majorVersion: Int
    let minorVersion: Int
    let patchVersion: Int
    let buildNumber: String
    let deviceModel: String
    let physicalMemoryBytes: UInt64
    let freeDiskBytes: Int64
    let totalDiskBytes: Int64
    let isSimulator: Bool

    /// Read-only comparison against the publicly documented affected iOS version range.
    /// Does NOT probe, trigger, or integrate any exploit.
    var isInDocumentedHotd0gVersionRange: Bool {
        if majorVersion < 15 { return false }
        if majorVersion > 27 { return false }
        if majorVersion == 27 && minorVersion > 3 { return false }
        return true
    }

    var hotd0gReferenceNote: String {
        if isSimulator {
            return "Đang chạy trên iOS Simulator — chỉ đọc thông tin phiên bản, không áp dụng cho môi trường hệ thống thật."
        }
        if isInDocumentedHotd0gVersionRange {
            return "Phiên bản iOS \(osVersion) (\(buildNumber)) nằm trong khoảng phiên bản được tài liệu công khai đề cập (iOS 15.0–27.3). Tuy nhiên bản Xynx này KHÔNG tích hợp và KHÔNG chạy mã khai thác; app vẫn chỉ hoạt động trong App Sandbox."
        }
        return "Phiên bản iOS \(osVersion) (\(buildNumber)) nằm ngoài khoảng 15.0–27.3 được tài liệu công khai đề cập. App hoạt động trong App Sandbox tiêu chuẩn."
    }

    var formattedMemory: String {
        ByteCountFormatter.string(fromByteCount: Int64(physicalMemoryBytes), countStyle: .memory)
    }

    var formattedFreeDisk: String {
        ByteCountFormatter.string(fromByteCount: freeDiskBytes, countStyle: .file)
    }

    var formattedTotalDisk: String {
        ByteCountFormatter.string(fromByteCount: totalDiskBytes, countStyle: .file)
    }

    static func current() -> SystemCompatibilityInfo {
        let device = UIDevice.current
        let v = ProcessInfo.processInfo.operatingSystemVersion
        let versionString = "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"

        var isSim = false
        #if targetEnvironment(simulator)
        isSim = true
        #endif

        let disk = readDiskSpace()

        return SystemCompatibilityInfo(
            osName: device.systemName,
            osVersion: versionString,
            majorVersion: v.majorVersion,
            minorVersion: v.minorVersion,
            patchVersion: v.patchVersion,
            buildNumber: readBuildNumber(),
            deviceModel: readHardwareModel(),
            physicalMemoryBytes: ProcessInfo.processInfo.physicalMemory,
            freeDiskBytes: disk.free,
            totalDiskBytes: disk.total,
            isSimulator: isSim
        )
    }

    private static func readBuildNumber() -> String {
        var size = 0
        sysctlbyname("kern.osversion", nil, &size, nil, 0)
        guard size > 0 else { return "Unknown" }
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname("kern.osversion", &buffer, &size, nil, 0)
        return String(cString: buffer)
    }

    private static func readHardwareModel() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        let identifier = mirror.children.reduce(into: "") { result, element in
            guard let value = element.value as? Int8, value != 0 else { return }
            result.append(Character(UnicodeScalar(UInt8(value))))
        }
        return identifier.isEmpty ? UIDevice.current.model : identifier
    }

    private static func readDiskSpace() -> (free: Int64, total: Int64) {
        let home = URL(fileURLWithPath: NSHomeDirectory())
        let values = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
        let free = values?.volumeAvailableCapacityForImportantUsage ?? 0
        let total = Int64(values?.volumeTotalCapacity ?? 0)
        return (free, total)
    }
}
