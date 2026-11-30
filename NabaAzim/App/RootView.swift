import NabaKit
import SwiftData
import SwiftUI

/// The site's five places — الرئيسية، رمضان، نفحات، السور، مكتبتي — in Apple's Liquid Glass tab bar,
/// with the player as the tab bar's accessory.
struct RootView: View {
    enum TabID: Hashable { case home, ramadan, nafahat, surahs, library }

    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.modelContext) private var context
    @AppStorage("appearance") private var appearance: Appearance = .system
    @State private var tab: TabID = .home

    var body: some View {
        @Bindable var app = app
        // Apple's own Liquid Glass tab bar with the site's five places; the player rides on it
        // as the tab bar's bottom accessory, the way Music and Podcasts do it.
        TabView(selection: $tab) {
            Tab("الرئيسية", systemImage: "house.fill", value: TabID.home) {
                HomeView()
            }
            Tab("رمضان", systemImage: "moon.stars.fill", value: TabID.ramadan) {
                NavigationStack {
                    AllCollectionsView(kind: .ramadan)
                        .navigationDestination(for: Route.self) { RouteView(route: $0) }
                }
            }
            Tab("نفحات", systemImage: "play.rectangle.fill", value: TabID.nafahat) {
                // Opens the full-screen clips; the tab itself never stays selected.
                Color.clear.siteBackground()
            }
            Tab("السور", systemImage: "book.fill", value: TabID.surahs) {
                NavigationStack {
                    SurahListView()
                        .navigationDestination(for: Route.self) { RouteView(route: $0) }
                }
            }
            Tab("مكتبتي", systemImage: "heart.fill", value: TabID.library) {
                LibraryView()
            }
        }
        .tint(Theme.accent)
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory(isEnabled: player.current != nil) {
            MiniPlayerView(compact: true)
        }
        .onChange(of: tab) { old, new in
            if new == .nafahat {
                app.isShowingNafahat = true
                tab = old
            }
        }
        .preferredColorScheme(appearance.scheme)
        .sheet(isPresented: $app.isShowingNowPlaying) {
            NowPlayingView()
        }
        .sheet(isPresented: $app.isShowingSearch) {
            SearchView()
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
        case "ramadan": tab = .ramadan
        case "search": app.isShowingSearch = true
        case "library": tab = .library
        case "surahs": tab = .surahs
        default: break
        }
    }
    #endif
}
