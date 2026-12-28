import SwiftUI

struct CompatibilityView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showJSON = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                XynxGlassCard(strokeColor: Color.xynxAccent.opacity(0.28), padding: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Báo cáo tương thích thiết bị", systemImage: "cpu.fill")
                                .font(.headline)
                            Spacer()
                            XynxBadgePill(
                                text: appState.compatibility.isSimulator ? "SIMULATOR" : "IPHONE/IPAD",
                                color: .xynxEmerald
                            )
                        }

                        HStack(spacing: 10) {
                            XynxMetricTile(title: "iOS", value: appState.compatibility.osVersion)
                            XynxMetricTile(title: "Build", value: appState.compatibility.buildNumber)
                            XynxMetricTile(title: "Model", value: appState.compatibility.deviceModel)
                        }

                        HStack(spacing: 10) {
                            XynxMetricTile(title: "RAM", value: appState.compatibility.formattedMemory)
                            XynxMetricTile(title: "Trống", value: appState.compatibility.formattedFreeDisk, accent: .xynxEmerald)
                            XynxMetricTile(title: "Tổng", value: appState.compatibility.formattedTotalDisk)
                        }
                    }
                }

                ForEach(appState.compatibilityChecks) { item in
                    XynxGlassCard(cornerRadius: 18, strokeColor: statusColor(item.status).opacity(0.28), padding: 14) {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 10) {
                                Image(systemName: item.status.iconName)
                                    .font(.title3)
                                    .foregroundStyle(statusColor(item.status))
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                                XynxBadgePill(text: item.status.rawValue, color: statusColor(item.status))
                            }

                            Text(item.detail)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.9))

                            Text(item.technicalReason)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        showJSON = true
                    } label: {
                        Label("Xem JSON", systemImage: "curlybraces")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.08))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    ShareLink(item: appState.diagnosticsReportJSON) {
                        Label("Xuất báo cáo", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.xynxAccent)
                            .foregroundStyle(Color.black)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
            .padding()
        }
        .background(Color.xynxBackground.ignoresSafeArea())
        .navigationTitle("Kiểm tra tương thích")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showJSON) {
            NavigationStack {
                ScrollView {
                    Text(appState.diagnosticsReportJSON)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
                .background(Color.xynxBackground)
                .navigationTitle("Diagnostics JSON")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Đóng") { showJSON = false }
                    }
                }
            }
        }
    }

    private func statusColor(_ status: CompatibilityStatus) -> Color {
        switch status {
        case .supported: return .xynxEmerald
        case .referenceOnly: return .xynxAccent
        case .limited: return .orange
        case .unsupported: return .red
        }
    }
}
