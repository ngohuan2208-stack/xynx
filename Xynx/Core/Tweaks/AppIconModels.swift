import Foundation

struct AppIconPreset: Identifiable, Hashable {
    let id: String
    let name: String
    let targetBundleID: String
    let symbolName: String
    let accentHex: String
    let secondaryHex: String
    let styleTag: String

    static let defaults: [AppIconPreset] = [
        AppIconPreset(
            id: "xynx_obsidian",
            name: "Obsidian Glass",
            targetBundleID: "com.xynx.app",
            symbolName: "sparkles",
            accentHex: "#22D3EE",
            secondaryHex: "#6366F1",
            styleTag: "Chính thức"
        ),
        AppIconPreset(
            id: "safari_cyber",
            name: "Cyber Compass",
            targetBundleID: "com.apple.mobilesafari",
            symbolName: "safari.fill",
            accentHex: "#06B6D4",
            secondaryHex: "#0F172A",
            styleTag: "Icon Pack"
        ),
        AppIconPreset(
            id: "music_aurora",
            name: "Aurora Audio",
            targetBundleID: "com.apple.Music",
            symbolName: "waveform",
            accentHex: "#A855F7",
            secondaryHex: "#EC4899",
            styleTag: "Icon Pack"
        ),
        AppIconPreset(
            id: "camera_mono",
            name: "Mono Shutter",
            targetBundleID: "com.apple.camera",
            symbolName: "camera.aperture",
            accentHex: "#E2E8F0",
            secondaryHex: "#334155",
            styleTag: "Tối giản"
        ),
        AppIconPreset(
            id: "files_vault",
            name: "Vault Blue",
            targetBundleID: "com.apple.DocumentsApp",
            symbolName: "folder.fill",
            accentHex: "#3B82F6",
            secondaryHex: "#1E293B",
            styleTag: "Tối giản"
        ),
        AppIconPreset(
            id: "settings_gear",
            name: "Carbon Gear",
            targetBundleID: "com.apple.Preferences",
            symbolName: "gearshape.2.fill",
            accentHex: "#64748B",
            secondaryHex: "#0F172A",
            styleTag: "Tối giản"
        )
    ]
}
