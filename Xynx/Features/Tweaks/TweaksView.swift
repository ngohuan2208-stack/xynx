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
                    VStack(spacing: 14) {
                        XynxBannerHeader(
                            imageName: "TweaksBanner",
                            badge: "SYSTEM LAB",
                            badgeColor: .xynxAccent,
                            secondaryBadge: selectedSegment.rawValue,
                            title: "Tinh chỉnh & Giao diện",
                            subtitle: "Bật cờ MobileGestalt (Dynamic Island…), tùy biến bộ icon riêng và dọn bộ nhớ tạm.",
                            height: 152
                        )

                        switch selectedSegment {
                        case .gestalt:
                            gestaltSection
                        case .icons:
                            iconCustomizerSection
                        case .cleaner:
                            cleanerSection
                        }
                    }
                    .padding()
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

        return VStack(spacing: 12) {
            XynxGlassCard(padding: 14) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Bản sao MobileGestalt")
                            .font(.subheadline.weight(.bold))
                        Text("Luôn tạo bản sao lưu trước khi ghi thay đổi.")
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
            }

            ForEach(GestaltTweakOption.presets) { option in
                XynxGlassCard(cornerRadius: 18, padding: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(isOn: Binding(
                            get: { draftFlags[option.plistKey] ?? false },
                            set: { draftFlags[option.plistKey] = $0 }
                        )) {
                            HStack(spacing: 12) {
                                Image(systemName: option.iconName)
                                    .font(.title3)
                                    .foregroundStyle(Color.xynxAccent)
                                    .frame(width: 38, height: 38)
                                    .background(Color.xynxAccent.opacity(0.14))
                                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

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
                }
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
                        .foregroundStyle(diff.isEmpty ? Color.secondary : Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(diff.isEmpty)
            }
        }
    }

    private var iconCustomizerSection: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            ForEach(AppIconPreset.defaults) { preset in
                XynxGlassCard(cornerRadius: 20, padding: 14) {
                    VStack(spacing: 11) {
                        ZStack {
                            if let preview = preset.previewAssetName {
                                Image(preview)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 78, height: 78)
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                                            .stroke(Color.white.opacity(0.16), lineWidth: 1)
                                    )
                            } else {
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(hex: preset.accentHex), Color(hex: preset.secondaryHex)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 78, height: 78)

                                Image(systemName: preset.symbolName)
                                    .font(.title.weight(.semibold))
                                    .foregroundStyle(.white)
                            }
                        }

                        VStack(spacing: 3) {
                            XynxBadgePill(
                                text: preset.styleTag,
                                color: preset.previewAssetName != nil ? .xynxMagenta : .xynxAccent
                            )
                            Text(preset.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text(preset.targetBundleID)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Button {
                            appState.showBanner("Đã chọn mẫu icon \"\(preset.name)\" cho \(preset.targetBundleID).")
                        } label: {
                            Text("Áp dụng mẫu")
                                .font(.caption.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.09))
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var cleanerSection: some View {
        XynxGlassCard(cornerRadius: 22, padding: 22) {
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
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.xynxAccent)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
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
