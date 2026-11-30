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
        // YouTube recitations play in YouTube's player, which must be on screen while it plays:
        // open «يُشغَّل الآن» whenever one starts, from any list or from the queue.
        .onChange(of: player.current?.track.id) { _, _ in
            if player.isYouTube, !app.isShowingNafahat { app.isShowingNowPlaying = true }
        }
        // A list someone shared: nabaazim://list?name=…&ids=…
        .onOpenURL { url in
            if let list = PlaylistLink.parse(url) {
                app.incomingList = (list.name, list.ids.filter { app.index.ref(trackID: $0) != nil })
            }
        }
        .alert("قائمة مشاركة", isPresented: Binding(get: { app.incomingList != nil }, set: { if !$0 { app.incomingList = nil } })) {
            Button("إضافة إلى قوائمي") {
                if let l = app.incomingList {
                    context.insert(Playlist(name: l.name, trackIDs: l.ids))
                    try? context.save()
                    tab = .library
                }
                app.incomingList = nil
            }
            Button("إلغاء", role: .cancel) { app.incomingList = nil }
        } message: {
            if let l = app.incomingList {
                Text("«\(l.name)» · \(ArabicText.count(l.ids.count, .recitation))")
            }
        }
        .onAppear {
            player.attach(context: context, downloads: downloads)
            #if DEBUG
            runScreenshotDemo()
            #endif
        }
    }

    #if DEBUG
    /// For automated screenshots on CI: `-demo nowPlaying`, `-demo nafahat`, `-demo search`, `-demo library`.
    private func runScreenshotDemo() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-demo"), i + 1 < args.count else { return }
        switch args[i + 1] {
        case "nowPlaying":
            if let ref = app.index.ref(trackID: "r1444.n07") {
                player.play(TrackRef(track: ref.track, collection: ref.collection, startAt: 1450), resume: false)
                app.isShowingNowPlaying = true
            }
        case "nafahat": app.isShowingNafahat = true
        case "fard": app.homePath = [.allCollections(.fard)]
        case "ramadan": app.homePath = [.allCollections(.ramadan)]
        case "search": tab = .search
        case "library": tab = .library
        default: break
        }
    }
    #endif
}
