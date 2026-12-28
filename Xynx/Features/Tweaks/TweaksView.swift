import SwiftUI
import UniformTypeIdentifiers

struct TweaksView: View {
    @EnvironmentObject private var appState: AppState
    @State private var draftFlags: [String: Bool] = [:]
    @State private var searchKey = ""
    @State private var selectedSegment: TweakSection = .gestalt
    @State private var showXMLPreview = false
    @State private var showDiffSheet = false
    @State private var showPlistImporter = false
    @State private var saveAsBinary = false

    enum TweakSection: String, CaseIterable, Identifiable {
        case gestalt = "MobileGestalt"
        case tools = "Hệ thống"
        case icons = "Icon App"

        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Chuyên mục", selection: $selectedSegment) {
                    ForEach(TweakSection.allCases) { section in
                        Text(section.rawValue).tag(section)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                ScrollView {
                    VStack(spacing: 14) {
                        XynxBannerHeader(
                            imageName: "TweaksBanner",
                            badge: "SYSTEM LAB",
                            badgeColor: .xynxAccent,
                            secondaryBadge: selectedSegment.rawValue,
                            title: "Tinh chỉnh & Kiểm tra",
                            subtitle: "Đọc/sửa tệp MobileGestalt thật, chuyển đổi XML/Binary plist, dọn cache & kiểm tra giới hạn sandbox.",
                            height: 150
                        )

                        switch selectedSegment {
                        case .gestalt:
                            gestaltSection
                        case .tools:
                            toolsSection
                        case .icons:
                            iconsSection
                        }
                    }
                    .padding()
                }
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Tinh chỉnh")
            .onAppear { draftFlags = appState.gestaltBoolFlags }
            .onChange(of: appState.gestaltBoolFlags) { draftFlags = $0 }
            .fileImporter(
                isPresented: $showPlistImporter,
                allowedContentTypes: [.propertyList, .xml, .data],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let first = urls.first {
                        appState.importMobileGestalt(from: first)
                    }
                case .failure(let error):
                    appState.showBanner("Lỗi chọn tệp plist: \(error.localizedDescription)")
                }
            }
            .sheet(isPresented: $showXMLPreview) {
                NavigationStack {
                    ScrollView {
                        Text(appState.gestaltEditor.readRawXML())
                            .font(.system(.caption, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                    .background(Color.xynxBackground)
                    .navigationTitle("MobileGestalt XML")
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Đóng") { showXMLPreview = false }
                        }
                    }
                }
            }
            .sheet(isPresented: $showDiffSheet) {
                diffPreviewSheet
            }
        }
    }

    private var gestaltSection: some View {
        let diff = appState.gestaltEditor.computeBoolDiff(newFlags: draftFlags)
        let filteredEntries = appState.gestaltEntries.filter { entry in
            searchKey.isEmpty || entry.key.localizedCaseInsensitiveContains(searchKey)
        }

        return VStack(spacing: 12) {
            XynxGlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(appState.gestaltEditor.hasImportedFile ? "Đã nạp tệp MobileGestalt thật" : "Chưa có tệp MobileGestalt")
                                .font(.subheadline.weight(.bold))
                            Text(appState.gestaltEditor.hasImportedFile
                                 ? "\(appState.gestaltEditor.currentFileFormatLabel()) • SHA-256: \(appState.gestaltEditor.currentSHA256Short())…"
                                 : "Nhập com.apple.MobileGestalt.plist thật để phân tích & chỉnh sửa.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            showPlistImporter = true
                        } label: {
                            Label("Nhập", systemImage: "square.and.arrow.down")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.xynxAccent.opacity(0.2))
                                .foregroundStyle(Color.xynxAccent)
                                .clipShape(Capsule())
                        }
                    }

                    if let fileURL = appState.gestaltEditor.currentFileURL {
                        HStack(spacing: 10) {
                            Button {
                                showXMLPreview = true
                            } label: {
                                Label("Xem XML", systemImage: "chevron.left.forwardslash.chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color.white.opacity(0.08))
                                    .clipShape(Capsule())
                            }

                            ShareLink(item: fileURL) {
                                Label("Xuất tệp", systemImage: "square.and.arrow.up")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(Color.white.opacity(0.08))
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
            }

            if appState.gestaltEditor.hasImportedFile {
                TextField("Tìm khóa trong MobileGestalt…", text: $searchKey)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Color.xynxCard)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )

                XynxGlassCard(padding: 12) {
                    Toggle("Lưu ra định dạng Binary Plist", isOn: $saveAsBinary)
                        .font(.subheadline)
                        .tint(.xynxAccent)
                }

                ForEach(filteredEntries.prefix(80)) { entry in
                    XynxGlassCard(cornerRadius: 16, padding: 12) {
                        if entry.scope == "CacheExtra" && entry.isBool {
                            Toggle(isOn: Binding(
                                get: { draftFlags[entry.key] ?? entry.boolValue ?? false },
                                set: { draftFlags[entry.key] = $0 }
                            )) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.key)
                                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                                    Text("\(entry.scope) • \(entry.valueType)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .tint(.xynxAccent)
                        } else {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.key)
                                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                                    Text("\(entry.scope) • \(entry.valueType)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(entry.valueDescription)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        showDiffSheet = true
                    } label: {
                        Label("Diff (\(diff.count))", systemImage: "doc.text.magnifyingglass")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.white.opacity(0.08))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(diff.isEmpty)

                    Button {
                        appState.saveGestaltFlags(draftFlags, asBinary: saveAsBinary)
                    } label: {
                        Label("Lưu & Backup", systemImage: "checkmark.shield.fill")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(diff.isEmpty ? Color.gray.opacity(0.25) : Color.xynxAccent)
                            .foregroundStyle(diff.isEmpty ? Color.secondary : Color.black)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(diff.isEmpty)
                }
            }
        }
    }

    private var toolsSection: some View {
        VStack(spacing: 12) {
            XynxGlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    Label("Respring / Làm mới giao diện", systemImage: "arrow.clockwise.circle.fill")
                        .font(.headline)
                    Text("iOS App Sandbox không cho phép ứng dụng bên thứ ba đóng SpringBoard để respring toàn máy khi không có quyền hệ thống hoặc lỗ hổng thực thi. Nút bên dưới sẽ làm mới thật toàn bộ dữ liệu và cache trong Xynx.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        appState.reloadAppState()
                    } label: {
                        Label("Tải lại dữ liệu Xynx", systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.xynxSecondary.opacity(0.25))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }

            XynxGlassCard(padding: 16) {
                VStack(spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Bộ nhớ tạm ứng dụng")
                                .font(.headline)
                            Text("Xóa thật các tệp trong thư mục tmp/ của app")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: appState.temporaryCacheBytes, countStyle: .file))
                            .font(.headline.monospaced())
                            .foregroundStyle(Color.xynxAccent)
                    }

                    Button {
                        appState.clearCache()
                    } label: {
                        Label("Dọn bộ nhớ tạm", systemImage: "trash.fill")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.xynxAccent)
                            .foregroundStyle(Color.black)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }

            XynxGlassCard(padding: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Kiểm tra tương thích (chỉ đọc)", systemImage: "shield.lefthalf.filled")
                        .font(.headline)
                    LabeledContent("iOS", value: "\(appState.compatibility.osVersion) (\(appState.compatibility.buildNumber))")
                        .font(.caption)
                    LabeledContent("Khoảng tham khảo công khai", value: "iOS 15.0 – 27.3")
                        .font(.caption)
                    LabeledContent("Trạng thái phiên bản", value: appState.compatibility.isInDocumentedHotd0gVersionRange ? "Nằm trong khoảng" : "Ngoài khoảng")
                        .font(.caption)
                    Text(appState.compatibility.hotd0gReferenceNote)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var iconsSection: some View {
        XynxGlassCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Bộ Icon Xynx")
                    .font(.headline)
                Text("Trên iOS tiêu chuẩn, ứng dụng chỉ có thể đổi icon của chính nó qua API chính thức (setAlternateIconName) và không thể thay đổi trực tiếp icon của các app hệ thống khác.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 16) {
                    VStack(spacing: 6) {
                        Image("IconObsidianPreview")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        Text("Obsidian Glass")
                            .font(.caption.weight(.semibold))
                    }
                    VStack(spacing: 6) {
                        Image("IconNeonPrism")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        Text("Neon Prism")
                            .font(.caption.weight(.semibold))
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
            }
        }
    }

    private var diffPreviewSheet: some View {
        let diff = appState.gestaltEditor.computeBoolDiff(newFlags: draftFlags)
        return NavigationStack {
            List(diff) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.key)
                        .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                    HStack {
                        Text(item.oldValue)
                            .foregroundStyle(.red.opacity(0.9))
                        Image(systemName: "arrow.right")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(item.newValue)
                            .foregroundStyle(.green)
                    }
                    .font(.caption.monospaced())
                }
            }
            .navigationTitle("Xem thay đổi (Diff)")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Đóng") { showDiffSheet = false }
                }
            }
        }
    }
}
