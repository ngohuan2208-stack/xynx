import Foundation
import UIKit

/// Represents what level of filesystem access the currently active provider offers.
enum AccessCapabilityLevel: String, Codable, CaseIterable {
    case workspaceOnly = "workspace_only"
    case bridgedContainer = "bridged_container"

    var displayTitle: String {
        switch self {
        case .workspaceOnly:
            return "Workspace cục bộ"
        case .bridgedContainer:
            return "Bridge mở rộng"
        }
    }

    var badgeColorName: String {
        switch self {
        case .workspaceOnly:
            return "orange"
        case .bridgedContainer:
            return "cyan"
        }
    }
}

/// Metadata describing an Application or App Group container.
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

/// Abstraction layer decoupling Xynx UI and Patch/Tweak engines from how
/// container directories are accessed on a given iOS build.
///
/// The open-source build ships with `WorkspaceOnlyAccessProvider` so all patch
/// authoring, plist/JSON editing, backup/restore, and preview workflows run
/// safely inside the app's own Documents directory.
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

/// Default safe provider operating inside `Documents/XynxWorkspace`.
final class WorkspaceOnlyAccessProvider: SandboxAccessProvider {
    let providerName: String = "Workspace Provider"
    let capabilityLevel: AccessCapabilityLevel = .workspaceOnly
    let statusSummary: String = "Chạy an toàn trong thư mục Documents/XynxWorkspace (chưa gắn backend ngoài)."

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

/// Captures runtime OS version and device metadata for compatibility reporting.
struct SystemCompatibilityInfo: Equatable {
    let osName: String
    let osVersion: String
    let buildNumber: String
    let deviceModel: String
    let isSimulator: Bool

    static func current() -> SystemCompatibilityInfo {
        let device = UIDevice.current
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let versionString = "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"

        var isSim = false
        #if targetEnvironment(simulator)
        isSim = true
        #endif

        return SystemCompatibilityInfo(
            osName: device.systemName,
            osVersion: versionString,
            buildNumber: readBuildNumber(),
            deviceModel: readHardwareModel(),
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
}
