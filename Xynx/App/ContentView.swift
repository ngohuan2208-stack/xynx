import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            HomeView()
                .tabItem {
                    Label("Trang chủ", systemImage: "house.fill")
                }
                .tag(AppState.Tab.home)

            WallpapersView()
                .tabItem {
                    Label("Hình nền", systemImage: "photo.stack.fill")
                }
                .tag(AppState.Tab.wallpapers)

            TweaksView()
                .tabItem {
                    Label("Tinh chỉnh", systemImage: "slider.horizontal.3")
                }
                .tag(AppState.Tab.tweaks)

            PatchesView()
                .tabItem {
                    Label("Patch", systemImage: "shippingbox.fill")
                }
                .tag(AppState.Tab.patches)

            FilesView()
                .tabItem {
                    Label("Tệp", systemImage: "folder.fill")
                }
                .tag(AppState.Tab.files)
        }
        .onOpenURL { url in
            let ext = url.pathExtension.lowercased()
            if ext == "tendies" {
                appState.importTendies(from: url)
            } else if ext == "3105" {
                appState.importPatchArchive(from: url)
            } else if ext == "plist" {
                appState.importMobileGestalt(from: url)
            }
        }
        .alert("Xynx", isPresented: Binding(
            get: { appState.statusBanner != nil },
            set: { if !$0 { appState.statusBanner = nil } }
        )) {
            Button("Đóng", role: .cancel) {
                appState.statusBanner = nil
            }
        } message: {
            Text(appState.statusBanner ?? "")
        }
    }
}
