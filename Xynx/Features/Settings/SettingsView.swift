import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Kiểm tra & Chẩn đoán") {
                    NavigationLink {
                        CompatibilityView()
                    } label: {
                        Label("Kiểm tra tương thích chi tiết", systemImage: "checkmark.shield.fill")
                    }

                    ShareLink(item: appState.diagnosticsReportJSON) {
                        Label("Xuất báo cáo chẩn đoán (JSON)", systemImage: "square.and.arrow.up")
                    }
                }

                Section("Thông số thiết bị") {
                    LabeledContent("Hệ điều hành", value: "\(appState.compatibility.osName) \(appState.compatibility.osVersion)")
                    LabeledContent("Build", value: appState.compatibility.buildNumber)
                    LabeledContent("Thiết bị", value: appState.compatibility.deviceModel)
                    LabeledContent("RAM", value: appState.compatibility.formattedMemory)
                    LabeledContent("Dung lượng trống", value: "\(appState.compatibility.formattedFreeDisk) / \(appState.compatibility.formattedTotalDisk)")
                    LabeledContent("Môi trường", value: appState.compatibility.isSimulator ? "Simulator" : "Thiết bị thật")
                }

                Section("Dung lượng Workspace") {
                    storageRow("Patch (.3105)", bytes: appState.storageBreakdown.patchesBytes)
                    storageRow("Hình nền (.tendies)", bytes: appState.storageBreakdown.wallpapersBytes)
                    storageRow("Containers", bytes: appState.storageBreakdown.containersBytes)
                    storageRow("MobileGestalt / Tweaks", bytes: appState.storageBreakdown.tweaksBytes)
                    storageRow("Bản sao lưu", bytes: appState.storageBreakdown.backupsBytes)
                    storageRow("Bộ nhớ tạm (tmp/)", bytes: appState.storageBreakdown.tempCacheBytes)
                }

                Section("Lớp truy cập dữ liệu") {
                    LabeledContent("Provider", value: appState.accessProvider.providerName)
                    LabeledContent("Chế độ", value: appState.accessProvider.capabilityLevel.displayTitle)
                    Text(appState.accessProvider.statusSummary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Bản sao lưu (\(appState.backups.count))") {
                    if appState.backups.isEmpty {
                        Text("Chưa có bản sao lưu nào.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(appState.backups) { snapshot in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(snapshot.label)
                                    .font(.subheadline.weight(.medium))
                                HStack(spacing: 6) {
                                    Text(snapshot.createdAt, style: .relative)
                                    Text("•")
                                    Text(ByteCountFormatter.string(fromByteCount: snapshot.byteSize, countStyle: .file))
                                    if let hash = snapshot.sha256 {
                                        Text("•")
                                        Text(hash.prefix(8))
                                            .font(.caption2.monospaced())
                                    }
                                }
                                .font(.caption2)
                                .foregroundStyle(.secondary)

                                if let orig = snapshot.originalRelativePath {
                                    Text("Đích: \(orig)")
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.secondary)
                                }

                                Button("Khôi phục tệp gốc") {
                                    appState.restoreBackup(snapshot)
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.xynxAccent)
                            }
                            .padding(.vertical, 2)
                            .swipeActions {
                                Button(role: .destructive) {
                                    appState.deleteBackup(snapshot)
                                } label: {
                                    Label("Xóa", systemImage: "trash")
                                }
                            }
                        }
                    }
                }

                Section("Thông tin dự án") {
                    LabeledContent("Phiên bản", value: "0.4.0 (Unsigned CI Build)")
                    LabeledContent("Bundle ID", value: "com.xynx.app")
                    LabeledContent("Định dạng hỗ trợ", value: ".3105, .tendies, .plist, .json, .zip")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Cài đặt")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }

    private func storageRow(_ title: String, bytes: Int64) -> some View {
        LabeledContent(title, value: ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
            .font(.subheadline)
    }
}
