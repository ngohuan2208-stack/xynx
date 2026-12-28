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

    var body: some View {
        let items = appState.store.listItems(in: directoryURL).filter { item in
            searchText.isEmpty || item.name.localizedCaseInsensitiveContains(searchText)
        }

        List {
            if items.isEmpty {
                Text("Thư mục trống.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(items) { item in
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
            }
        }
        .scrollContentBackground(.hidden)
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
                Text(item.formattedSize)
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
        default: return "doc.text.fill"
        }
    }
}

struct FileEditorView: View {
    @EnvironmentObject private var appState: AppState
    let fileURL: URL

    @State private var content = ""
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 0) {
            TextEditor(text: $content)
                .font(.system(.caption, design: .monospaced))
                .padding(8)
                .scrollContentBackground(.hidden)
                .background(Color.xynxCard)
        }
        .background(Color.xynxBackground.ignoresSafeArea())
        .navigationTitle(fileURL.lastPathComponent)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Lưu") {
                    saveFile()
                }
            }
        }
        .onAppear {
            if !loaded {
                if let data = try? Data(contentsOf: fileURL),
                   let text = String(data: data, encoding: .utf8) {
                    content = text
                } else {
                    content = "// Không thể hiển thị định dạng nhị phân."
                }
                loaded = true
            }
        }
    }

    private func saveFile() {
        do {
            _ = try appState.store.createBackupSnapshot(
                for: fileURL,
                label: "Backup trước khi sửa \(fileURL.lastPathComponent)"
            )
            try content.data(using: .utf8)?.write(to: fileURL, options: .atomic)
            appState.refreshAll()
            appState.showBanner("Đã lưu \(fileURL.lastPathComponent) và tạo bản sao lưu.")
        } catch {
            appState.showBanner("Không thể lưu tệp: \(error.localizedDescription)")
        }
    }
}
