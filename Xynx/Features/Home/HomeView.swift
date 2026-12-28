import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    XynxBannerHeader(
                        imageName: "HeroBanner",
                        badge: "XYNX 0.4",
                        badgeColor: .xynxAccent,
                        secondaryBadge: appState.accessProvider.capabilityLevel.displayTitle,
                        title: "Lõi thực tế & Minh bạch",
                        subtitle: "Giải nén ZIP thật cho .3105 / .tendies • Sửa & trộn Plist/JSON • Kiểm tra SHA-256 • Không dữ liệu giả",
                        height: 186
                    )

                    deviceStatusCard
                    environmentCheckCard
                    quickActionsGrid
                }
                .padding()
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Xynx")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }

    private var deviceStatusCard: some View {
        XynxGlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Thông số thiết bị thật", systemImage: "iphone.gen3")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Spacer()
                    XynxBadgePill(
                        text: appState.compatibility.isSimulator ? "SIMULATOR" : "DEVICE",
                        color: .xynxEmerald
                    )
                }

                HStack(spacing: 10) {
                    XynxMetricTile(title: "Hệ điều hành", value: "\(appState.compatibility.osName) \(appState.compatibility.osVersion)")
                    XynxMetricTile(title: "Build", value: appState.compatibility.buildNumber)
                    XynxMetricTile(title: "Model", value: appState.compatibility.deviceModel)
                }

                HStack(spacing: 10) {
                    XynxMetricTile(title: "RAM", value: appState.compatibility.formattedMemory)
                    XynxMetricTile(title: "Trống", value: appState.compatibility.formattedFreeDisk, accent: .xynxEmerald)
                    XynxMetricTile(title: "Workspace", value: ByteCountFormatter.string(fromByteCount: appState.workspaceBytes, countStyle: .file), accent: .xynxAccent)
                }

                HStack(spacing: 10) {
                    XynxMetricTile(title: ".tendies thật", value: "\(appState.wallpapers.count) gói", accent: .xynxMagenta)
                    XynxMetricTile(title: ".3105 thật", value: "\(appState.patches.count) gói", accent: .xynxSecondary)
                    XynxMetricTile(title: "Sao lưu", value: "\(appState.backups.count)", accent: .xynxEmerald)
                }
            }
        }
    }

    private var environmentCheckCard: some View {
        NavigationLink {
            CompatibilityView()
        } label: {
            XynxGlassCard(strokeColor: Color.orange.opacity(0.32), padding: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("Kiểm tra tương thích", systemImage: "checkmark.shield.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Spacer()
                        XynxBadgePill(text: "CHI TIẾT", color: .orange)
                    }

                    Text(appState.compatibility.hotd0gReferenceNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var quickActionsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            actionCard(
                title: "Nhập .tendies",
                subtitle: "Giải nén & xem trước",
                icon: "photo.stack.fill",
                color: .xynxMagenta
            ) {
                appState.selectedTab = .wallpapers
            }

            actionCard(
                title: "MobileGestalt",
                subtitle: "Đọc/sửa plist thật",
                icon: "doc.badge.gearshape.fill",
                color: .xynxAccent
            ) {
                appState.selectedTab = .tweaks
            }

            actionCard(
                title: "Nhập .3105",
                subtitle: "Trộn plist/JSON sâu",
                icon: "shippingbox.fill",
                color: .xynxSecondary
            ) {
                appState.selectedTab = .patches
            }

            actionCard(
                title: "Dọn bộ nhớ tạm",
                subtitle: ByteCountFormatter.string(fromByteCount: appState.temporaryCacheBytes, countStyle: .file),
                icon: "sparkles",
                color: .orange
            ) {
                appState.clearCache()
            }
        }
    }

    private func actionCard(title: String, subtitle: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            XynxGlassCard(cornerRadius: 18, padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: icon)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(color)
                        .frame(width: 40, height: 40)
                        .background(color.opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .buttonStyle(.plain)
    }
}
