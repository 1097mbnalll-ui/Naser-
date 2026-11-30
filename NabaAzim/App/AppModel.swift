import Foundation
import NabaKit
import Observation

/// App-wide state: the catalog and what the UI is presenting.
@MainActor
@Observable
final class AppModel {
    /// The catalog on display. It starts from the copy shipped in the app (or a newer one saved
    /// from the web) and is replaced when `refreshCatalog()` finds a newer one online, so new
    /// recordings appear without an app update.
    private(set) var index: CatalogIndex
    let nafahat: [Nafha]
    var isShowingNowPlaying = false
    var isShowingNafahat = false
    /// The header's search field opens search as a sheet, like the site's search box.
    var isShowingSearch = false
    /// The home tab's navigation stack, so a section card can open its years.
    var homePath: [Route] = []
    /// «الجديد منذ آخر زيارة»: recordings that were not in the catalog last time the app opened.
    private(set) var newTrackIDs: Set<String>
    /// A list someone shared, waiting for the listener to accept it.
    var incomingList: (name: String, ids: [String])?
    @ObservationIgnored private var generatedAt: String
    @ObservationIgnored private var lastRefresh: Date?

    /// Where the newest catalog is published (the same file the app ships, kept up to date on the site).
    static let remoteCatalogURL = URL(string: "https://1097mbnalll-ui.github.io/qatami/app/catalog.json")!

    private static var cachedCatalogURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("catalog-remote.json")
    }

    init() {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let bundled = try? Data(contentsOf: url),
              let bundledCatalog = try? Catalog.decode(from: bundled)
        else {
            // The catalog ships inside the app; failing here means a broken build, not a user problem.
            fatalError("catalog.json is missing or invalid in the app bundle")
        }
        // A copy saved from the web wins only when it is newer than the one in this build.
        var catalog = bundledCatalog
        if let saved = try? Data(contentsOf: Self.cachedCatalogURL),
           let savedCatalog = try? Catalog.decode(from: saved),
           savedCatalog.generatedAt > catalog.generatedAt, !savedCatalog.collections.isEmpty {
            catalog = savedCatalog
        }
        let index = CatalogIndex(catalog: catalog)
        self.index = index
        generatedAt = catalog.generatedAt
        let all = index.allTrackIDs
        if let known = UserDefaults.standard.stringArray(forKey: "knownTracks") {
            newTrackIDs = all.subtracting(known)
        } else {
            newTrackIDs = [] // first launch: nothing is "new" yet
        }
        UserDefaults.standard.set(Array(all), forKey: "knownTracks")
        nafahat = Bundle.main.url(forResource: "nafahat", withExtension: "json")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? Nafha.decodeList(from: $0) } ?? []
    }

    /// Looks for a newer catalog online and switches to it. Quietly does nothing when offline
    /// or when the file online is not newer or cannot be read.
    func refreshCatalog() async {
        if let last = lastRefresh, Date.now.timeIntervalSince(last) < 15 * 60 { return }
        lastRefresh = .now
        var request = URLRequest(url: Self.remoteCatalogURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let catalog = try? Catalog.decode(from: data),
              catalog.generatedAt > generatedAt,
              !catalog.collections.isEmpty
        else { return }
        try? data.write(to: Self.cachedCatalogURL, options: .atomic)
        let fresh = CatalogIndex(catalog: catalog)
        let added = fresh.allTrackIDs.subtracting(index.allTrackIDs)
        index = fresh
        generatedAt = catalog.generatedAt
        newTrackIDs.formUnion(added)
        let known = Set(UserDefaults.standard.stringArray(forKey: "knownTracks") ?? [])
        UserDefaults.standard.set(Array(known.union(fresh.allTrackIDs)), forKey: "knownTracks")
    }

    /// One clip for today, the same all day.
    var nafhaOfTheDay: Nafha? {
        guard !nafahat.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: .now) ?? 0
        return nafahat[day % nafahat.count]
    }
}

/// Everything a NavigationStack can push.
enum Route: Hashable {
    case collection(CatalogCollection)
    case allCollections(CatalogCollection.Kind)
    case surah(Int)
    case surahs
    case releases
    case playlist(UUID)
}
