import SwiftUI

struct TweaksView: View {
    @EnvironmentObject private var appState: AppState
    @State private var draftFlags: [String: Bool] = [:]
    @State private var selectedSegment: TweakSection = .gestalt
    @State private var showXMLPreview = false
    @State private var showDiffSheet = false

    enum TweakSection: String, CaseIterable, Identifiable {
        case gestalt = "MobileGestalt"
        case icons = "Icon App"
        case cleaner = "Dọn dẹp"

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
                    switch selectedSegment {
                    case .gestalt:
                        gestaltSection
                    case .icons:
                        iconCustomizerSection
                    case .cleaner:
                        cleanerSection
                    }
                }
            }
            .background(Color.xynxBackground.ignoresSafeArea())
            .navigationTitle("Tinh chỉnh")
            .onAppear {
                draftFlags = appState.gestaltFlags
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
        let diff = appState.gestaltEditor.computeDiff(newFlags: draftFlags)

        return VStack(spacing: 14) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("MobileGestalt Lab")
                        .font(.headline)
                    Text("Chỉnh sửa an toàn trên bản sao plist kèm sao lưu tự động.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    showXMLPreview = true
                } label: {
                    Label("XML", systemImage: "chevron.left.forwardslash.chevron.right")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Capsule())
                }
            }
            .padding(16)
            .background(Color.xynxCard)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            ForEach(GestaltTweakOption.presets) { option in
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: Binding(
                        get: { draftFlags[option.plistKey] ?? false },
                        set: { draftFlags[option.plistKey] = $0 }
                    )) {
                        HStack(spacing: 12) {
                            Image(systemName: option.iconName)
                                .font(.title3)
                                .foregroundStyle(Color.xynxAccent)
                                .frame(width: 36, height: 36)
                                .background(Color.xynxAccent.opacity(0.14))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.title)
                                    .font(.subheadline.weight(.semibold))
                                Text(option.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .tint(.xynxAccent)

                    Text("Key: \(option.plistKey) • \(option.riskNote)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(14)
                .background(Color.xynxCard)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.06), lineWidth: 1)
                )
            }

            HStack(spacing: 12) {
                Button {
                    showDiffSheet = true
                } label: {
                    Label("Xem Diff (\(diff.count))", systemImage: "doc.text.magnifyingglass")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.08))
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(diff.isEmpty)

                Button {
                    appState.saveGestaltFlags(draftFlags)
                } label: {
                    Label("Lưu & Backup", systemImage: "checkmark.shield.fill")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(diff.isEmpty ? Color.gray.opacity(0.25) : Color.xynxAccent)
                        .foregroundStyle(diff.isEmpty ? .secondary : .black)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(diff.isEmpty)
            }
        }
        .padding()
    }

    private var iconCustomizerSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Bộ Icon tùy chỉnh")
                    .font(.headline)
                Text("Xem trước các mẫu icon pack của riêng Xynx và áp dụng qua workspace / preset cấu hình.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.xynxCard)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                ForEach(AppIconPreset.defaults) { preset in
                    VStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [Color(hex: preset.accentHex), Color(hex: preset.secondaryHex)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 72, height: 72)

                            Image(systemName: preset.symbolName)
                                .font(.title.weight(.semibold))
                                .foregroundStyle(.white)
                        }

                        VStack(spacing: 2) {
                            Text(preset.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text(preset.targetBundleID)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Button {
                            appState.showBanner("Đã chọn preset \"\(preset.name)\" cho \(preset.targetBundleID).")
                        } label: {
                            Text("Áp dụng mẫu")
                                .font(.caption.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(Color.white.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }
                    .padding(14)
                    .background(Color.xynxCard)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.white.opacity(0.06), lineWidth: 1)
                    )
                }
            }
        }
        .padding()
    }

    private var cleanerSection: some View {
        VStack(spacing: 14) {
            VStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.largeTitle)
                    .foregroundStyle(Color.xynxAccent)
                Text("Dung lượng bộ nhớ tạm")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(ByteCountFormatter.string(fromByteCount: appState.temporaryCacheBytes, countStyle: .file))
                    .font(.title.weight(.bold))
                Button {
                    appState.clearCache()
                } label: {
                    Label("Dọn ngay", systemImage: "trash.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.xynxAccent)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
            .padding(20)
            .background(Color.xynxCard)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .padding()
    }

    private var diffPreviewSheet: some View {
        let diff = appState.gestaltEditor.computeDiff(newFlags: draftFlags)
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
