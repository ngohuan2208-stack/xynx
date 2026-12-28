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
                        badge: "XYNX 0.2",
                        badgeColor: .xynxAccent,
                        secondaryBadge: appState.accessProvider.capabilityLevel.displayTitle,
                        title: "Tinh chỉnh & Quản lý iOS",
                        subtitle: "Hình nền .tendies • Patch .3105 • MobileGestalt Lab • Icon Pack • Sao lưu an toàn",
                        height: 192
                    )

                    deviceStatusCard

                    quickActionsGrid

                    featuredWallpaperStrip

                    overviewNoticeCard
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
                    Label("Trạng thái thiết bị", systemImage: "iphone.gen3")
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
                    XynxMetricTile(title: "Hình nền .tendies", value: "\(appState.wallpapers.count) gói", accent: .xynxAccent)
                    XynxMetricTile(title: "Patch .3105", value: "\(appState.patches.count) gói", accent: .xynxSecondary)
                    XynxMetricTile(title: "Sao lưu", value: "\(appState.backups.count)", accent: .xynxEmerald)
                }
            }
        }
    }

    private var quickActionsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            actionCard(
                title: "Hình nền .tendies",
                subtitle: "Nhập & áp dụng",
                icon: "photo.stack.fill",
                color: .xynxMagenta
            ) {
                appState.selectedTab = .wallpapers
            }

            actionCard(
                title: "MobileGestalt",
                subtitle: "Dynamic Island & UI",
                icon: "capsule.fill",
                color: .xynxAccent
            ) {
                appState.selectedTab = .tweaks
            }

            actionCard(
                title: "Patch .3105",
                subtitle: "Tạo & áp dụng gói",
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

    private var featuredWallpaperStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Hình nền nổi bật")
                    .font(.headline)
                    .foregroundStyle(.white)
                Spacer()
                Button("Xem tất cả") {
                    appState.selectedTab = .wallpapers
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.xynxAccent)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(appState.wallpapers.prefix(4)) { pkg in
                        Button {
                            appState.selectedTab = .wallpapers
                        } label: {
                            ZStack(alignment: .bottomLeading) {
                                Group {
                                    if let asset = pkg.previewAssetName {
                                        Image(asset)
                                            .resizable()
                                            .scaledToFill()
                                    } else {
                                        LinearGradient(
                                            colors: [Color.xynxSecondary, Color.xynxAccent],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    }
                                }
                                .frame(width: 126, height: 186)
                                .clipped()

                                LinearGradient(
                                    colors: [.clear, .black.opacity(0.75)],
                                    startPoint: .center,
                                    endPoint: .bottom
                                )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(pkg.displayName)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text(pkg.author)
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.72))
                                }
                                .padding(10)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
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

    private var overviewNoticeCard: some View {
        XynxGlassCard(strokeColor: Color.xynxAccent.opacity(0.28), padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.title3)
                    .foregroundStyle(Color.xynxAccent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Chế độ Workspace an toàn")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Mọi thao tác sửa MobileGestalt, patch .3105 và hình nền .tendies đều đi qua SandboxAccessProvider và tự động tạo bản sao lưu trước khi ghi.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
