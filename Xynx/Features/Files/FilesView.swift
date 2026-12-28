import SwiftUI

struct FilesView: View {
    @EnvironmentObject private var appState: AppState
    @State private var selectedArea: FileArea = .workspace
    @State private var searchText = ""

    enum FileArea: String, CaseIterable, Identifiable {
        case workspace = "Workspace"
        case application = "Application"
        case appGroup = "App Group"

        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Picker("Vùng", selection: $selectedArea) {
                    ForEach(FileArea.allCases) { area in
                        Text(area.rawValue).tag(area)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                DirectoryListView(directoryURL: currentRootURL, searchText: searchText)
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Tệp")
            .searchable(text: $searchText, prompt: "Tìm tệp hoặc identifier")
        }
    }

    private var currentRootURL: URL {
        switch selectedArea {
        case .workspace:
            return appState.store.rootURL
        case .application:
            return appState.store.containersURL.appendingPathComponent("Application", isDirectory: true)
        case .appGroup:
            return appState.store.containersURL.appendingPathComponent("AppGroup", isDirectory: true)
        }
    }
}

struct DirectoryListView: View {
    @EnvironmentObject private var appState: AppState
    let directoryURL: URL
    var searchText: String = ""

    @State private var items: [WorkspaceFileItem] = []
    @State private var showNewFolderAlert = false
    @State private var showNewFileAlert = false
    @State private var newItemName = ""
    @State private var renameTarget: WorkspaceFileItem?
    @State private var renameText = ""

    var body: some View {
        let filtered = items.filter { item in
            searchText.isEmpty || item.name.localizedCaseInsensitiveContains(searchText)
        }

        List {
            if filtered.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "folder")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("Thư mục trống")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("Bấm nút + ở góc phải để tạo thư mục hoặc tệp mới.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 28)
                .listRowBackground(Color.clear)
            } else {
                ForEach(filtered) { item in
                    Group {
                        if item.isDirectory {
                            NavigationLink {
                                DirectoryListView(directoryURL: item.url)
                                    .navigationTitle(item.name)
                            } label: {
                                fileRow(item)
                            }
                        } else {
                            NavigationLink {
                                FileEditorView(fileURL: item.url)
                            } label: {
                                fileRow(item)
                            }
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            deleteItem(item)
                        } label: {
                            Label("Xóa", systemImage: "trash")
                        }
                        Button {
                            renameText = item.name
                            renameTarget = item
                        } label: {
                            Label("Đổi tên", systemImage: "pencil")
                        }
                        .tint(.orange)
                    }
                    .swipeActions(edge: .leading) {
                        if !item.isDirectory {
                            ShareLink(item: item.url) {
                                Label("Chia sẻ", systemImage: "square.and.arrow.up")
                            }
                            .tint(Color.xynxAccent)

                            Button {
                                duplicateItem(item)
                            } label: {
                                Label("Nhân bản", systemImage: "doc.on.doc")
                            }
                            .tint(Color.xynxSecondary)

                            if ["zip", "3105", "tendies"].contains(item.fileExtension) {
                                Button {
                                    extractArchive(item)
                                } label: {
                                    Label("Giải nén", systemImage: "archivebox")
                                }
                                .tint(Color.xynxEmerald)
                            }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        newItemName = ""
                        showNewFolderAlert = true
                    } label: {
                        Label("Tạo thư mục", systemImage: "folder.badge.plus")
                    }
                    Button {
                        newItemName = "config.json"
                        showNewFileAlert = true
                    } label: {
                        Label("Tạo tệp mới", systemImage: "doc.badge.plus")
                    }
                    Button {
                        reload()
                    } label: {
                        Label("Làm mới", systemImage: "arrow.clockwise")
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                }
            }
        }
        .alert("Tạo thư mục mới", isPresented: $showNewFolderAlert) {
            TextField("Tên thư mục", text: $newItemName)
            Button("Hủy", role: .cancel) {}
            Button("Tạo") { createFolder() }
        }
        .alert("Tạo tệp mới", isPresented: $showNewFileAlert) {
            TextField("Tên tệp (ví dụ: config.json)", text: $newItemName)
            Button("Hủy", role: .cancel) {}
            Button("Tạo") { createFile() }
        }
        .alert("Đổi tên", isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField("Tên mới", text: $renameText)
            Button("Hủy", role: .cancel) { renameTarget = nil }
            Button("Lưu") { commitRename() }
        }
        .onAppear { reload() }
        .onChange(of: directoryURL) { _ in reload() }
    }

    private func reload() {
        items = appState.store.listItems(in: directoryURL)
    }

    private func createFolder() {
        do {
            _ = try appState.store.createDirectory(named: newItemName, in: directoryURL)
            reload()
            appState.refreshAll()
        } catch {
            appState.showBanner("Lỗi tạo thư mục: \(error.localizedDescription)")
        }
    }

    private func createFile() {
        let ext = (newItemName as NSString).pathExtension.lowercased()
        let initial: String
        if ext == "json" {
            initial = "{\n  \n}\n"
        } else if ext == "plist" {
            initial = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0">
            <dict>
            </dict>
            </plist>
            """
        } else {
            initial = ""
        }
        do {
            _ = try appState.store.createFile(named: newItemName, content: initial, in: directoryURL)
            reload()
            appState.refreshAll()
        } catch {
            appState.showBanner("Lỗi tạo tệp: \(error.localizedDescription)")
        }
    }

    private func commitRename() {
        guard let target = renameTarget else { return }
        renameTarget = nil
        do {
            _ = try appState.store.renameItem(at: target.url, to: renameText)
            reload()
            appState.refreshAll()
        } catch {
            appState.showBanner("Lỗi đổi tên: \(error.localizedDescription)")
        }
    }

    private func duplicateItem(_ item: WorkspaceFileItem) {
        do {
            _ = try appState.store.duplicateItem(at: item.url)
            reload()
            appState.refreshAll()
        } catch {
            appState.showBanner("Lỗi nhân bản: \(error.localizedDescription)")
        }
    }

    private func extractArchive(_ item: WorkspaceFileItem) {
        do {
            let folderName = item.url.deletingPathExtension().lastPathComponent
            let dest = directoryURL.appendingPathComponent("\(folderName)-extracted", isDirectory: true)
            let entries = try ZipArchive.extract(archiveURL: item.url, to: dest)
            reload()
            appState.refreshAll()
            appState.showBanner("Đã giải nén \(entries.count) mục vào \(dest.lastPathComponent).")
        } catch {
            appState.showBanner("Lỗi giải nén: \(error.localizedDescription)")
        }
    }

    private func deleteItem(_ item: WorkspaceFileItem) {
        do {
            try appState.store.deleteItem(at: item.url)
            reload()
            appState.refreshAll()
        } catch {
            appState.showBanner("Lỗi xóa: \(error.localizedDescription)")
        }
    }

    private func fileRow(_ item: WorkspaceFileItem) -> some View {
        HStack(spacing: 12) {
            Image(systemName: iconName(for: item))
                .font(.title3)
                .foregroundStyle(item.isDirectory ? Color.xynxAccent : Color.xynxSecondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.subheadline.weight(.medium))
                HStack(spacing: 6) {
                    Text(item.formattedSize)
                    if let date = item.modifiedAt {
                        Text("•")
                        Text(date, style: .date)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private func iconName(for item: WorkspaceFileItem) -> String {
        if item.isDirectory { return "folder.fill" }
        switch item.fileExtension {
        case "plist": return "list.bullet.rectangle.fill"
        case "json": return "curlybraces"
        case "3105": return "shippingbox.fill"
        case "tendies": return "photo.stack.fill"
        default: return "doc.text.fill"
        }
    }
}

struct FileEditorView: View {
    @EnvironmentObject private var appState: AppState
    let fileURL: URL

    @State private var content = ""
    @State private var loaded = false
    @State private var format: StructuredDataFormat = .utf8Text
    @State private var sha256Text = "—"
    @State private var byteCount: Int = 0
    @State private var showInfo = false

    private var ext: String { fileURL.pathExtension.lowercased() }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                XynxBadgePill(text: format.rawValue, color: .xynxAccent)
                Spacer()
                Text(ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file))
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.xynxBackground)

            TextEditor(text: $content)
                .font(.system(.caption, design: .monospaced))
                .padding(8)
                .scrollContentBackground(.hidden)
                .background(Color.xynxCard)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
        }
        .background(Color.xynxBackground.ignoresSafeArea())
        .navigationTitle(fileURL.lastPathComponent)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    if ext == "json" || format == .json {
                        Button {
                            prettyPrintJSON()
                        } label: {
                            Label("Định dạng JSON", systemImage: "text.alignleft")
                        }
                    }
                    if ext == "plist" || format == .plistXML || format == .plistBinary {
                        Button {
                            saveAsBinaryPlist()
                        } label: {
                            Label("Xuất thành Binary Plist", systemImage: "doc.zipper")
                        }
                    }
                    Button {
                        validateSyntax()
                    } label: {
                        Label("Kiểm tra cú pháp", systemImage: "checkmark.seal")
                    }
                    Button {
                        showInfo = true
                    } label: {
                        Label("Thông tin & SHA-256", systemImage: "info.circle")
                    }
                    ShareLink(item: fileURL) {
                        Label("Chia sẻ tệp", systemImage: "square.and.arrow.up")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }

                Button("Lưu") {
                    saveFile()
                }
            }
        }
        .alert("Thông tin tệp", isPresented: $showInfo) {
            Button("Đóng", role: .cancel) {}
        } message: {
            Text("Định dạng: \(format.rawValue)\nKích thước: \(ByteCountFormatter.string(fromByteCount: Int64(byteCount), countStyle: .file))\nSHA-256: \(sha256Text)")
        }
        .onAppear { loadIfNeeded() }
    }

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        guard let data = try? Data(contentsOf: fileURL) else {
            content = "// Không thể đọc tệp."
            return
        }
        byteCount = data.count
        sha256Text = PlistJSONTools.sha256Hex(of: data)
        format = PlistJSONTools.detectFormat(of: data, fileExtension: ext)

        if format == .plistBinary, let xml = try? PlistJSONTools.convertPlistToXMLString(data) {
            content = xml
        } else if let text = String(data: data, encoding: .utf8) {
            content = text
        } else {
            content = "// Tệp nhị phân (\(data.count) bytes) — dùng Chia sẻ để mở bằng công cụ khác."
        }
    }

    private func validateSyntax() {
        if ext == "json" || format == .json {
            if let error = PlistJSONTools.validateJSON(content) {
                appState.showBanner("JSON lỗi cú pháp: \(error.localizedDescription)")
            } else {
                appState.showBanner("JSON hợp lệ.")
            }
        } else if ext == "plist" || format == .plistXML || format == .plistBinary {
            if let error = PlistJSONTools.validatePlist(content) {
                appState.showBanner("Plist lỗi cú pháp: \(error.localizedDescription)")
            } else {
                appState.showBanner("Plist XML hợp lệ.")
            }
        } else {
            appState.showBanner("Tệp văn bản thuần (\(content.utf8.count) bytes).")
        }
    }

    private func prettyPrintJSON() {
        do {
            content = try PlistJSONTools.prettyPrintJSON(content)
        } catch {
            appState.showBanner("Không thể định dạng JSON: \(error.localizedDescription)")
        }
    }

    private func saveAsBinaryPlist() {
        do {
            let binaryData = try PlistJSONTools.convertXMLPlistToBinary(content)
            _ = try appState.store.createBackupSnapshot(
                for: fileURL,
                label: "Backup trước khi chuyển Binary \(fileURL.lastPathComponent)"
            )
            try binaryData.write(to: fileURL, options: .atomic)
            format = .plistBinary
            byteCount = binaryData.count
            sha256Text = PlistJSONTools.sha256Hex(of: binaryData)
            appState.refreshAll()
            appState.showBanner("Đã chuyển sang Binary Plist và tạo backup.")
        } catch {
            appState.showBanner("Lỗi chuyển Binary Plist: \(error.localizedDescription)")
        }
    }

    private func saveFile() {
        if ext == "json" || format == .json, let err = PlistJSONTools.validateJSON(content) {
            appState.showBanner("Không lưu vì JSON lỗi: \(err.localizedDescription)")
            return
        }
        if ext == "plist" || format == .plistXML, let err = PlistJSONTools.validatePlist(content) {
            appState.showBanner("Không lưu vì Plist lỗi: \(err.localizedDescription)")
            return
        }
        do {
            _ = try appState.store.createBackupSnapshot(
                for: fileURL,
                label: "Backup trước khi sửa \(fileURL.lastPathComponent)"
            )
            let data = content.data(using: .utf8) ?? Data()
            try data.write(to: fileURL, options: .atomic)
            byteCount = data.count
            sha256Text = PlistJSONTools.sha256Hex(of: data)
            appState.refreshAll()
            appState.showBanner("Đã lưu \(fileURL.lastPathComponent) (SHA-256: \(sha256Text.prefix(8))…) và tạo bản sao lưu.")
        } catch {
            appState.showBanner("Không thể lưu tệp: \(error.localizedDescription)")
        }
    }
}
