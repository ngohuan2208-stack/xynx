import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Khả năng tương thích") {
                    LabeledContent("Hệ điều hành", value: "\(appState.compatibility.osName) \(appState.compatibility.osVersion)")
                    LabeledContent("Build", value: appState.compatibility.buildNumber)
                    LabeledContent("Thiết bị", value: appState.compatibility.deviceModel)
                    LabeledContent("Môi trường", value: appState.compatibility.isSimulator ? "Simulator" : "Thiết bị thật")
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
                                HStack {
                                    Text(snapshot.createdAt, style: .relative)
                                    Text("•")
                                    Text(ByteCountFormatter.string(fromByteCount: snapshot.byteSize, countStyle: .file))
                                }
                                .font(.caption2)
                                .foregroundStyle(.secondary)

                                if snapshot.label.contains("MobileGestalt") {
                                    Button("Khôi phục MobileGestalt") {
                                        appState.restoreGestaltBackup(snapshot)
                                    }
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Color.xynxAccent)
                                }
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
                    LabeledContent("Phiên bản", value: "0.2.0 (Unsigned CI Build)")
                    LabeledContent("Bundle ID", value: "com.xynx.app")
                    LabeledContent("Định dạng hỗ trợ", value: ".3105, .tendies")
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
}
