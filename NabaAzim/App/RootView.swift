import NabaKit
import SwiftData
import SwiftUI

/// The site's five places — الرئيسية، رمضان، نفحات، السور، مكتبتي — in its floating frosted bar
/// with a gold lens that slides to the current place, and the night-brown player card above it.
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
        TabView(selection: $tab) {
            Tab("الرئيسية", systemImage: "house", value: TabID.home) {
                HomeView().toolbarVisibility(.hidden, for: .tabBar)
            }
            Tab("رمضان", systemImage: "moon", value: TabID.ramadan) {
                NavigationStack {
                    AllCollectionsView(kind: .ramadan)
                        .navigationDestination(for: Route.self) { RouteView(route: $0) }
                }
                .toolbarVisibility(.hidden, for: .tabBar)
            }
            Tab("السور", systemImage: "book", value: TabID.surahs) {
                NavigationStack {
                    SurahListView()
                        .navigationDestination(for: Route.self) { RouteView(route: $0) }
                }
                .toolbarVisibility(.hidden, for: .tabBar)
            }
            Tab("مكتبتي", systemImage: "heart", value: TabID.library) {
                LibraryView().toolbarVisibility(.hidden, for: .tabBar)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 8) {
                if player.current != nil {
                    MiniPlayerView()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                SiteTabBar(selection: $tab) { app.isShowingNafahat = true }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
            .animation(.spring(duration: 0.35), value: player.current != nil)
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

/// `.bnav`: a frosted pill floating off the edges, five places, a gold lens on the current one.
private struct SiteTabBar: View {
    @Binding var selection: RootView.TabID
    let openNafahat: () -> Void
    @Namespace private var lens

    private struct Place: Identifiable {
        let id: RootView.TabID
        let title: String
        let symbol: String
    }

    private let items: [Place] = [
        Place(id: .home, title: "الرئيسية", symbol: "house"),
        Place(id: .ramadan, title: "رمضان", symbol: "moon"),
        Place(id: .nafahat, title: "نفحات", symbol: "play.rectangle"),
        Place(id: .surahs, title: "السور", symbol: "book"),
        Place(id: .library, title: "مكتبتي", symbol: "heart"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { place in
                let id = place.id, title = place.title, symbol = place.symbol
                let on = selection == id
                Button {
                    if id == .nafahat { openNafahat() } else { withAnimation(.spring(duration: 0.42, bounce: 0.3)) { selection = id } }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: symbol)
                            .font(.system(size: 19, weight: .regular))
                            .scaleEffect(on ? 1.06 : 1)
                        Text(title).font(.ui(.caption2, on ? .semibold : .medium))
                    }
                    .foregroundStyle(on ? Theme.rgb(0x1A1209) : Theme.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background {
                        if on {
                            Capsule()
                                .fill(Theme.gold)
                                .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
                                .shadow(color: Theme.rgb(0x8F6A22, 0.6), radius: 6, y: 6)
                                .matchedGeometryEffect(id: "lens", in: lens)
                        }
                    }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(6)
        .frame(height: Theme.bottomBarHeight)
        .background(.ultraThinMaterial, in: .capsule)
        .background(Theme.surface.opacity(0.78), in: .capsule)
        .overlay(Capsule().strokeBorder(Theme.lineStrong.opacity(0.55), lineWidth: 1))
        .shadow(color: Theme.rgb(0x3C280A, 0.35), radius: 14, y: 14)
    }
}
