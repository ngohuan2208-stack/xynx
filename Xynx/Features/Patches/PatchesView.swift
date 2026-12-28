import SwiftUI

struct PatchesView: View {
    @EnvironmentObject private var appState: AppState
    @State private var showCreateSheet = false
    @State private var newName = ""
    @State private var newAuthor = ""
    @State private var newDescription = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    XynxBannerHeader(
                        imageName: "PatchBanner",
                        badge: ".3105 ENGINE",
                        badgeColor: .xynxSecondary,
                        secondaryBadge: "\(appState.patches.count) gói",
                        title: "Kho Patch di động",
                        subtitle: "Tạo workspace .3105, cấu hình biến động qua settings.json và sao lưu tự động.",
                        height: 158
                    )

                    ForEach(appState.patches) { patch in
                        NavigationLink {
                            PatchDetailView(patch: patch)
                        } label: {
                            XynxGlassCard(cornerRadius: 18, padding: 14) {
                                HStack(spacing: 12) {
                                    Image(systemName: "shippingbox.fill")
                                        .font(.title3)
                                        .foregroundStyle(Color.xynxSecondary)
                                        .frame(width: 44, height: 44)
                                        .background(Color.xynxSecondary.opacity(0.16))
                                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(patch.name)
                                            .font(.headline)
                                            .foregroundStyle(.white)
                                        Text("\(patch.mappings.count) tệp ánh xạ • \(patch.settings.fields.count) tùy chỉnh")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }

                    Text("Mỗi patch lưu tại XynxWorkspace/Patches/<tên>/ gồm settings.json cùng hai thư mục Application/ và AppGroup/.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
                .padding()
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Patch .3105")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showCreateSheet = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showCreateSheet) {
                NavigationStack {
                    Form {
                        Section("Thông tin gói") {
                            TextField("Tên patch (ví dụ: MyTheme)", text: $newName)
                            TextField("Tác giả", text: $newAuthor)
                            TextField("Mô tả ngắn", text: $newDescription)
                        }
                    }
                    .navigationTitle("Tạo Patch mới")
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Hủy") { showCreateSheet = false }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Tạo") {
                                appState.createPatch(name: newName, author: newAuthor, description: newDescription)
                                newName = ""
                                newAuthor = ""
                                newDescription = ""
                                showCreateSheet = false
                            }
                            .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }
            }
        }
    }
}

struct PatchDetailView: View {
    @EnvironmentObject private var appState: AppState
    let patch: PatchPackage

    @State private var fieldValues: [String: String] = [:]

    var body: some View {
        Form {
            Section("Thông tin") {
                LabeledContent("Tên", value: patch.name)
                LabeledContent("Tác giả", value: patch.settings.author ?? "Không rõ")
                LabeledContent("Schema", value: "v\(patch.settings.schemaVersion)")
                if let desc = patch.settings.description, !desc.isEmpty {
                    Text(desc)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if !patch.settings.fields.isEmpty {
                Section("Tùy chỉnh (settings.json)") {
                    ForEach(patch.settings.fields) { field in
                        fieldEditor(for: field)
                    }
                }
            }

            Section("Ánh xạ đích (\(patch.mappings.count))") {
                if patch.mappings.isEmpty {
                    Text("Chưa có tệp nào trong Application/ hoặc AppGroup/.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(patch.mappings) { mapping in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(mapping.scope.rawValue)/\(mapping.containerIdentifier)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Color.xynxAccent)
                            Text(mapping.relativePath)
                                .font(.system(.caption, design: .monospaced))
                            Text(mapping.mode.rawValue)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 2)
                    }
                }
            }

            Section {
                Button {
                    appState.applyPatch(patch, values: fieldValues)
                } label: {
                    Label("Áp dụng & Backup tự động", systemImage: "play.fill")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .font(.headline)
                }
                .disabled(patch.mappings.isEmpty)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.xynxBackground.ignoresSafeArea())
        .navigationTitle(patch.name)
        .onAppear {
            for field in patch.settings.fields {
                if fieldValues[field.id] == nil {
                    fieldValues[field.id] = field.defaultValue?.stringValue ?? ""
                }
            }
        }
    }

    @ViewBuilder
    private func fieldEditor(for field: PatchSettingField) -> some View {
        switch field.type {
        case .bool:
            Toggle(field.label, isOn: Binding(
                get: { (fieldValues[field.id] ?? field.defaultValue?.stringValue ?? "false") == "true" },
                set: { fieldValues[field.id] = $0 ? "true" : "false" }
            ))
        case .select:
            Picker(field.label, selection: Binding(
                get: { fieldValues[field.id] ?? field.options?.first ?? "" },
                set: { fieldValues[field.id] = $0 }
            )) {
                ForEach(field.options ?? [], id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        case .string, .number:
            VStack(alignment: .leading, spacing: 4) {
                Text(field.label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField(field.placeholder ?? field.label, text: Binding(
                    get: { fieldValues[field.id] ?? "" },
                    set: { fieldValues[field.id] = $0 }
                ))
            }
        }
    }
}
