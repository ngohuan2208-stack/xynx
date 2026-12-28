import SwiftUI
import UIKit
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
        list.append(.zip)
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
                        secondaryBadge: "\(appState.wallpapers.count) gói thật",
                        title: "Trình quản lý .tendies",
                        subtitle: "Giải nén ZIP thật, xem trước ảnh bên trong gói, kiểm tra descriptor & mã băm SHA-256."
                    )

                    if let stagedID = appState.stagedWallpaperID,
                       let staged = appState.wallpapers.first(where: { $0.id == stagedID }) {
                        stagedCard(staged)
                    }

                    importButton

                    if appState.wallpapers.isEmpty {
                        XynxGlassCard(padding: 24) {
                            VStack(spacing: 10) {
                                Image(systemName: "photo.stack")
                                    .font(.largeTitle)
                                    .foregroundStyle(.secondary)
                                Text("Chưa có tệp .tendies nào")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text("Nhập một tệp .tendies thật từ ứng dụng Tệp hoặc chia sẻ trực tiếp sang Xynx để giải nén và kiểm tra nội dung.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 14) {
                            ForEach(appState.wallpapers) { pkg in
                                wallpaperCard(pkg)
                            }
                        }
                    }

                    XynxGlassCard(strokeColor: Color.orange.opacity(0.28), padding: 14) {
                        HStack(alignment: .top, spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text("Giới hạn thực tế của iOS App Sandbox: Xynx giải nén, xác minh và quản lý thật tệp .tendies trong Documents/XynxWorkspace/Wallpapers, nhưng không thể tự ghi trực tiếp vào PosterBoard hệ thống khi chưa có quyền hệ thống.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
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
                Text("Nhập & giải nén tệp .tendies")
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

    private func stagedCard(_ pkg: TendiesWallpaperPackage) -> some View {
        XynxGlassCard(strokeColor: Color.xynxEmerald.opacity(0.35), padding: 14) {
            HStack(spacing: 12) {
                thumbnail(pkg, width: 46, height: 76, cornerRadius: 10)

                VStack(alignment: .leading, spacing: 4) {
                    XynxBadgePill(text: "ĐÃ CHỌN TRONG WORKSPACE", color: .xynxEmerald)
                    Text(pkg.displayName)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("\(pkg.entryCount) tệp • SHA-256: \(pkg.shortHash)")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Button("Bỏ") {
                    appState.clearStagedWallpaper()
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
        let isStaged = appState.stagedWallpaperID == pkg.id

        return VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                thumbnail(pkg, width: nil, height: 200, cornerRadius: 16)

                if isStaged {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(Color.xynxEmerald)
                        .background(Circle().fill(.black.opacity(0.6)))
                        .padding(10)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { selectedPackage = pkg }

            VStack(alignment: .leading, spacing: 2) {
                Text(pkg.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text("\(pkg.formattedSize) • \(pkg.entryCount) tệp")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Button {
                appState.stageWallpaper(pkg)
            } label: {
                Text(isStaged ? "Đã chọn" : "Chọn gói")
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isStaged ? Color.xynxEmerald.opacity(0.18) : Color.xynxAccent)
                    .foregroundStyle(isStaged ? Color.xynxEmerald : Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(Color.xynxCard)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isStaged ? Color.xynxEmerald.opacity(0.45) : Color.white.opacity(0.07), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func thumbnail(_ pkg: TendiesWallpaperPackage, width: CGFloat?, height: CGFloat, cornerRadius: CGFloat) -> some View {
        Group {
            if let url = appState.wallpaperManager.previewImageURL(for: pkg),
               let uiImage = UIImage(contentsOfFile: url.path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [Color(hex: "#1E293B"), Color.xynxSecondary.opacity(0.5), Color.xynxAccent.opacity(0.35)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(
                    VStack(spacing: 6) {
                        Image(systemName: "archivebox.fill")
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
}

struct TendiesDetailSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    let package: TendiesWallpaperPackage

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let url = appState.wallpaperManager.previewImageURL(for: package),
                       let image = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 340)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }

                    XynxGlassCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(package.displayName)
                                .font(.title3.weight(.bold))
                            LabeledContent("Tên tệp", value: package.fileName).font(.caption)
                            LabeledContent("Kích thước", value: package.formattedSize).font(.caption)
                            LabeledContent("Số tệp bên trong", value: "\(package.entryCount)").font(.caption)
                            LabeledContent("Descriptor", value: "\(package.descriptorCount)").font(.caption)
                            LabeledContent("SHA-256", value: package.shortHash + "…").font(.caption.monospaced())
                        }
                    }

                    if !package.entriesPreview.isEmpty {
                        XynxGlassCard(padding: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Nội dung tệp nén (\(package.entriesPreview.count) mục đầu)")
                                    .font(.subheadline.weight(.semibold))
                                ForEach(package.entriesPreview, id: \.self) { entry in
                                    Text(entry)
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }

                    HStack(spacing: 12) {
                        ShareLink(item: appState.wallpaperManager.archiveFileURL(for: package)) {
                            Label("Chia sẻ", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.white.opacity(0.08))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        Button(role: .destructive) {
                            appState.deleteWallpaper(package)
                            dismiss()
                        } label: {
                            Label("Xóa", systemImage: "trash")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.red.opacity(0.16))
                                .foregroundStyle(.red)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .padding()
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Chi tiết .tendies")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }
}
