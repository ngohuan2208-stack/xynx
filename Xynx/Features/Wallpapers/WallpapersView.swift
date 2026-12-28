import SwiftUI
import UniformTypeIdentifiers

struct WallpapersView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showFileImporter = false
    @State private var selectedPackage: TendiesWallpaperPackage?

    private let tendiesTypes: [UTType] = {
        var list: [UTType] = []
        if let custom = UTType(filenameExtension: "tendies") {
            list.append(custom)
        }
        list.append(.archive)
        list.append(.data)
        return list
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    XynxBannerHeader(
                        imageName: "TendiesBanner",
                        badge: ".TENDIES LAB",
                        badgeColor: .xynxAccent,
                        secondaryBadge: "\(appState.wallpapers.count) gói",
                        title: "Kho hình nền .tendies",
                        subtitle: "Nhập tệp .tendies, xem trước giao diện màn hình khóa và áp dụng kèm sao lưu tự động."
                    )

                    if let activeID = appState.activeWallpaperID,
                       let active = appState.wallpapers.first(where: { $0.id == activeID }) {
                        activeWallpaperCard(active)
                    }

                    importButton

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                        ForEach(appState.wallpapers) { pkg in
                            wallpaperCard(pkg)
                        }
                    }

                    infoNoticeCard
                }
                .padding()
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Hình nền")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showFileImporter = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: tendiesTypes,
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let first = urls.first {
                        appState.importTendies(from: first)
                    }
                case .failure(let error):
                    appState.showBanner("Lỗi chọn tệp: \(error.localizedDescription)")
                }
            }
            .sheet(item: $selectedPackage) { pkg in
                TendiesDetailSheet(package: pkg)
            }
        }
    }

    private var importButton: some View {
        Button {
            showFileImporter = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "square.and.arrow.down.fill")
                    .font(.subheadline.weight(.semibold))
                Text("Nhập tệp hình nền .tendies")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .opacity(0.65)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                LinearGradient(
                    colors: [Color.xynxAccent.opacity(0.22), Color.xynxSecondary.opacity(0.2)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.xynxAccent.opacity(0.35), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func activeWallpaperCard(_ pkg: TendiesWallpaperPackage) -> some View {
        XynxGlassCard(strokeColor: Color.xynxEmerald.opacity(0.35), padding: 14) {
            HStack(spacing: 12) {
                wallpaperThumbnail(pkg, width: 48, height: 84, cornerRadius: 12)

                VStack(alignment: .leading, spacing: 4) {
                    XynxBadgePill(text: "ĐANG ÁP DỤNG", color: .xynxEmerald)
                    Text(pkg.displayName)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text(pkg.fileName)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button("Gỡ") {
                    appState.removeActiveWallpaper()
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.red.opacity(0.18))
                .foregroundStyle(.red.opacity(0.95))
                .clipShape(Capsule())
            }
        }
    }

    private func wallpaperCard(_ pkg: TendiesWallpaperPackage) -> some View {
        let isActive = appState.activeWallpaperID == pkg.id

        return VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .top) {
                wallpaperThumbnail(pkg, width: nil, height: 220, cornerRadius: 18)

                // Minimalist iOS Lock Screen clock preview overlay
                VStack(spacing: 2) {
                    Text("Thứ Hai, 28 thg 12")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("09:41")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.45), radius: 6, y: 2)
                }
                .padding(.top, 22)

                if isActive {
                    HStack {
                        Spacer()
                        Image(systemName: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(Color.xynxEmerald)
                            .background(Circle().fill(.black.opacity(0.55)))
                    }
                    .padding(10)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture {
                selectedPackage = pkg
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(pkg.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(pkg.formattedSize)
                    Text("•")
                    Text(pkg.isBuiltInSample ? "Mẫu Xynx" : "Đã nhập")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }

            Button {
                appState.applyWallpaper(pkg)
            } label: {
                Text(isActive ? "Đã kích hoạt" : "Áp dụng")
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isActive ? Color.xynxEmerald.opacity(0.18) : Color.xynxAccent)
                    .foregroundStyle(isActive ? Color.xynxEmerald : Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(Color.xynxCard)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(isActive ? Color.xynxEmerald.opacity(0.45) : Color.white.opacity(0.07), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func wallpaperThumbnail(_ pkg: TendiesWallpaperPackage, width: CGFloat?, height: CGFloat, cornerRadius: CGFloat) -> some View {
        Group {
            if let assetName = pkg.previewAssetName {
                Image(assetName)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [Color(hex: "#1E293B"), Color.xynxSecondary.opacity(0.6), Color.xynxAccent.opacity(0.4)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(
                    VStack(spacing: 6) {
                        Image(systemName: "photo.badge.plus")
                            .font(.title2)
                            .foregroundStyle(.white.opacity(0.85))
                        Text(".tendies")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.white.opacity(0.75))
                    }
                )
            }
        }
        .frame(maxWidth: width == nil ? .infinity : width, minHeight: height, maxHeight: height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private var infoNoticeCard: some View {
        XynxGlassCard(strokeColor: Color.white.opacity(0.07), padding: 14) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(Color.xynxAccent)
                Text("Mọi tệp .tendies nhập vào được lưu tại XynxWorkspace/Wallpapers/ và quản lý trạng thái qua SandboxAccessProvider. Bản mã nguồn này tự động sao lưu cấu hình đang hoạt động trước mỗi lần chuyển hình nền.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct TendiesDetailSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let package: TendiesWallpaperPackage

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ZStack(alignment: .top) {
                        Group {
                            if let asset = package.previewAssetName {
                                Image(asset)
                                    .resizable()
                                    .scaledToFill()
                            } else {
                                LinearGradient(
                                    colors: [Color(hex: "#0F172A"), Color.xynxSecondary, Color.xynxAccent],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            }
                        }
                        .frame(width: 210, height: 400)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 34, style: .continuous)
                                .stroke(Color.white.opacity(0.2), lineWidth: 2)
                        )

                        VStack(spacing: 4) {
                            Capsule()
                                .fill(.black)
                                .frame(width: 68, height: 20)
                                .padding(.top, 10)
                            Text("Thứ Hai, 28 tháng 12")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.9))
                                .padding(.top, 18)
                            Text("09:41")
                                .font(.system(size: 46, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.45), radius: 8, y: 2)
                        }
                    }
                    .padding(.top, 8)

                    XynxGlassCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(package.displayName)
                                .font(.title3.weight(.bold))
                            Text(package.description)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Divider().opacity(0.25)
                            LabeledContent("Tệp gói", value: package.fileName)
                                .font(.caption)
                            LabeledContent("Tác giả", value: package.author)
                                .font(.caption)
                            LabeledContent("Kích thước", value: package.formattedSize)
                                .font(.caption)
                            LabeledContent("Descriptor", value: "\(package.descriptorCount) lớp")
                                .font(.caption)
                        }
                    }

                    HStack(spacing: 12) {
                        if !package.isBuiltInSample {
                            Button(role: .destructive) {
                                appState.deleteWallpaper(package)
                                dismiss()
                            } label: {
                                Label("Xóa gói", systemImage: "trash")
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Color.red.opacity(0.16))
                                    .foregroundStyle(.red)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }

                        Button {
                            appState.applyWallpaper(package)
                            dismiss()
                        } label: {
                            Label("Áp dụng hình nền", systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.xynxAccent)
                                .foregroundStyle(.black)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .padding()
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Xem trước")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}
