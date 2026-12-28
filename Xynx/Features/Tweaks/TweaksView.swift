import SwiftUI
import UniformTypeIdentifiers

struct TweaksView: View {
    @EnvironmentObject private var appState: AppState
    @State private var draftFlags: [String: Bool] = [:]
    @State private var searchKey = ""
    @State private var selectedFilter: KeyTypeFilter = .all
    @State private var selectedSegment: TweakSection = .gestalt
    @State private var showXMLPreview = false
    @State private var showDiffSheet = false
    @State private var showPlistImporter = false
    @State private var showAddKeySheet = false
    @State private var editingEntry: GestaltKeyEntry?
    @State private var saveAsBinary = false

    enum TweakSection: String, CaseIterable, Identifiable {
        case gestalt = "MobileGestalt"
        case tools = "Hệ thống"
        case icons = "Icon App"

        var id: String { rawValue }
    }

    enum KeyTypeFilter: String, CaseIterable, Identifiable {
        case all = "Tất cả"
        case bool = "Bool"
        case string = "String"
        case number = "Number"
        case data = "Data"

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
                            title: "Tinh chỉnh nâng cao",
                            subtitle: "Sửa khóa Bool/String/Number trong MobileGestalt thật, thêm/xóa khóa, kiểm tra Respring & tương thích.",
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
            .sheet(isPresented: $showAddKeySheet) {
                GestaltKeyEditorSheet(
                    title: "Thêm khóa mới (CacheExtra)",
                    initialKey: "",
                    initialType: .bool,
                    initialValue: "true",
                    isNewKey: true,
                    saveAsBinary: saveAsBinary
                )
            }
            .sheet(item: $editingEntry) { entry in
                GestaltKeyEditorSheet(
                    title: "Chỉnh sửa khóa",
                    initialKey: entry.key,
                    initialType: entry.editableType ?? .string,
                    initialValue: entry.valueDescription,
                    isNewKey: false,
                    saveAsBinary: saveAsBinary
                )
            }
        }
    }

    private var gestaltSection: some View {
        let diff = appState.gestaltEditor.computeBoolDiff(newFlags: draftFlags)
        let filteredEntries = appState.gestaltEntries.filter { entry in
            let matchesSearch = searchKey.isEmpty || entry.key.localizedCaseInsensitiveContains(searchKey)
            let matchesType: Bool
            switch selectedFilter {
            case .all: matchesType = true
            case .bool: matchesType = entry.valueType == "Bool"
            case .string: matchesType = entry.valueType == "String"
            case .number: matchesType = entry.valueType == "Number"
            case .data: matchesType = entry.valueType == "Data" || entry.valueType == "Array"
            }
            return matchesSearch && matchesType
        }

        return VStack(spacing: 12) {
            XynxGlassCard(padding: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(appState.gestaltEditor.hasImportedFile ? "Đã nạp MobileGestalt thật" : "Chưa có tệp MobileGestalt")
                                .font(.subheadline.weight(.bold))
                            Text(appState.gestaltEditor.hasImportedFile
                                 ? "\(appState.gestaltEntries.count) khóa • \(appState.gestaltEditor.currentFileFormatLabel()) • \(appState.gestaltEditor.currentSHA256Short())…"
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
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Button {
                                    showAddKeySheet = true
                                } label: {
                                    Label("Thêm khóa", systemImage: "plus")
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(Color.xynxSecondary.opacity(0.22))
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                }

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

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(KeyTypeFilter.allCases) { filter in
                            Button {
                                selectedFilter = filter
                            } label: {
                                XynxBadgePill(
                                    text: filter.rawValue,
                                    color: selectedFilter == filter ? .black : .white,
                                    solidBackground: selectedFilter == filter ? Color.xynxAccent : Color.white.opacity(0.08)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                XynxGlassCard(padding: 12) {
                    Toggle("Lưu ra định dạng Binary Plist", isOn: $saveAsBinary)
                        .font(.subheadline)
                        .tint(.xynxAccent)
                }

                ForEach(filteredEntries.prefix(120)) { entry in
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
                            HStack(spacing: 10) {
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

                                if entry.editableType != nil {
                                    Button {
                                        editingEntry = entry
                                    } label: {
                                        Image(systemName: "pencil.circle.fill")
                                            .foregroundStyle(Color.xynxAccent)
                                    }
                                    .buttonStyle(.plain)
                                }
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
        let respringCap = appState.respringService.checkAvailability()

        return VStack(spacing: 12) {
            XynxGlassCard(strokeColor: respringCap.isSupported ? Color.xynxEmerald.opacity(0.3) : Color.orange.opacity(0.3), padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Respring an toàn", systemImage: "arrow.clockwise.circle.fill")
                            .font(.headline)
                        Spacer()
                        XynxBadgePill(
                            text: respringCap.shortLabel,
                            color: respringCap.isSupported ? .xynxEmerald : .orange
                        )
                    }

                    Text(respringCap.message)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        Button {
                            appState.triggerSafeRespringCheck()
                        } label: {
                            Label("Thử Respring", systemImage: "power")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.orange.opacity(0.2))
                                .foregroundStyle(.orange)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }

                        Button {
                            appState.reloadAppState()
                        } label: {
                            Label("Tải lại Xynx", systemImage: "arrow.triangle.2.circlepath")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(Color.xynxSecondary.opacity(0.25))
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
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

            NavigationLink {
                CompatibilityView()
            } label: {
                XynxGlassCard(padding: 16) {
                    HStack {
                        Label("Mở màn hình Kiểm tra tương thích", systemImage: "checkmark.shield.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)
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

struct GestaltKeyEditorSheet: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    let title: String
    let isNewKey: Bool
    let saveAsBinary: Bool

    @State private var keyName: String
    @State private var valueType: GestaltValueType
    @State private var rawValue: String

    init(title: String, initialKey: String, initialType: GestaltValueType, initialValue: String, isNewKey: Bool, saveAsBinary: Bool) {
        self.title = title
        self.isNewKey = isNewKey
        self.saveAsBinary = saveAsBinary
        _keyName = State(initialValue: initialKey)
        _valueType = State(initialValue: initialType)
        _rawValue = State(initialValue: initialValue)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Khóa") {
                    TextField("Tên khóa (ví dụ: MyCustomFlag)", text: $keyName)
                        .disabled(!isNewKey)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .font(.system(.body, design: .monospaced))
                }

                Section("Kiểu & Giá trị") {
                    Picker("Kiểu dữ liệu", selection: $valueType) {
                        ForEach(GestaltValueType.allCases) { t in
                            Text(t.rawValue).tag(t)
                        }
                    }

                    if valueType == .bool {
                        Toggle("Giá trị Bool", isOn: Binding(
                            get: { (rawValue as NSString).boolValue },
                            set: { rawValue = $0 ? "true" : "false" }
                        ))
                    } else {
                        TextField("Giá trị", text: $rawValue)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .font(.system(.body, design: .monospaced))
                    }
                }

                if !isNewKey {
                    Section {
                        Button(role: .destructive) {
                            appState.deleteGestaltExtraKey(keyName, asBinary: saveAsBinary)
                            dismiss()
                        } label: {
                            Label("Xóa khóa này", systemImage: "trash")
                                .frame(maxWidth: .infinity, alignment: .center)
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Lưu") {
                        appState.setGestaltExtraValue(key: keyName, type: valueType, rawValue: rawValue, asBinary: saveAsBinary)
                        dismiss()
                    }
                    .disabled(keyName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
