import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    heroCard
                    deviceStatusCard
                    quickActionsGrid
                    overviewNoticeCard
                }
                .padding()
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Xynx")
        }
    }

    private var heroCard: some View {
        ZStack(alignment: .bottomLeading) {
            Image("HeroBanner")
                .resizable()
                .scaledToFill()
                .frame(height: 185)
                .clipped()
                .overlay(
                    LinearGradient(
                        colors: [.black.opacity(0.15), .black.opacity(0.75)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text("XYNX 0.1")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.xynxAccent.opacity(0.22))
                        .foregroundStyle(Color.xynxAccent)
                        .clipShape(Capsule())

                    Text(appState.accessProvider.capabilityLevel.displayTitle)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.12))
                        .foregroundStyle(.white.opacity(0.9))
                        .clipShape(Capsule())
                }

                Text("Quản lý Patch & Tinh chỉnh iOS")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)

                Text("Tương thích workspace .3105 • MobileGestalt Lab • Icon Pack • Sao lưu an toàn")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.78))
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
    }

    private var deviceStatusCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Trạng thái thiết bị", systemImage: "iphone.gen3")
                .font(.headline)
                .foregroundStyle(.white)

            HStack(spacing: 12) {
                statPill(title: "Phiên bản", value: "\(appState.compatibility.osName) \(appState.compatibility.osVersion)")
                statPill(title: "Build", value: appState.compatibility.buildNumber)
                statPill(title: "Model", value: appState.compatibility.deviceModel)
            }

            HStack(spacing: 12) {
                statPill(title: "Patch .3105", value: "\(appState.patches.count) gói")
                statPill(title: "Bản sao lưu", value: "\(appState.backups.count)")
            }
        }
        .padding(16)
        .background(Color.xynxCard)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }

    private func statPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var quickActionsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            actionCard(
                title: "MobileGestalt",
                subtitle: "Dynamic Island & cờ UI",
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
                title: "Trình duyệt Tệp",
                subtitle: "Plist, JSON & Container",
                icon: "folder.fill",
                color: .emeraldAccent
            ) {
                appState.selectedTab = .files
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
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(color)
                    .frame(width: 38, height: 38)
                    .background(color.opacity(0.16))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(Color.xynxCard)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var overviewNoticeCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "shield.lefthalf.filled")
                .font(.title3)
                .foregroundStyle(Color.xynxAccent)
            VStack(alignment: .leading, spacing: 4) {
                Text("Chế độ Workspace an toàn")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text("Bản mã nguồn này tách riêng lớp truy cập hệ thống qua protocol SandboxAccessProvider và không nhúng sẵn mã khai thác. Mọi thao tác sửa plist/patch đều chạy an toàn và tự sao lưu trước khi ghi.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color.xynxCard)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.xynxAccent.opacity(0.25), lineWidth: 1)
        )
    }
}

private extension Color {
    static let emeraldAccent = Color(hex: "#34D399")
}
