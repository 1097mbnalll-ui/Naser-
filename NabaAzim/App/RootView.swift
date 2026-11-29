import NabaKit
import SwiftData
import SwiftUI

/// Two tabs and search, the iOS 26 way: a floating Liquid Glass tab bar, search as its own
/// tab at the trailing end, and the mini player as the tab bar's bottom accessory.
struct RootView: View {
    enum TabID: Hashable { case listen, library, search }

    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.modelContext) private var context
    @State private var tab: TabID = .listen

    var body: some View {
        @Bindable var app = app
        TabView(selection: $tab) {
            Tab("استمع", systemImage: "house.fill", value: .listen) {
                HomeView()
            }
            Tab("مكتبتي", systemImage: "books.vertical.fill", value: .library) {
                LibraryView()
            }
            Tab(value: .search, role: .search) {
                SearchView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        // Shown only while something is loaded; before that, Home's «أكمل» card does the job.
        .tabViewBottomAccessory(isEnabled: player.current != nil) {
            MiniPlayerView()
        }
        .sheet(isPresented: $app.isShowingNowPlaying) {
            NowPlayingView()
        }
        .fullScreenCover(isPresented: $app.isShowingNafahat) {
            NafahatView()
        }
        .onAppear { player.attach(context: context, downloads: downloads) }
    }
}
