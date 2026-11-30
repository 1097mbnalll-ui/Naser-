import Foundation
import NabaKit
import Observation

/// App-wide state: the catalog and what the UI is presenting.
@MainActor
@Observable
final class AppModel {
    let index: CatalogIndex
    let nafahat: [Nafha]
    var isShowingNowPlaying = false
    var isShowingNafahat = false
    /// The header's search field opens search as a sheet, like the site's search box.
    var isShowingSearch = false
    /// The home tab's navigation stack, so a section card can open its years.
    var homePath: [Route] = []
    /// «الجديد منذ آخر زيارة»: recordings that were not in the catalog last time the app opened.
    let newTrackIDs: Set<String>
    /// A list someone shared, waiting for the listener to accept it.
    var incomingList: (name: String, ids: [String])?

    init() {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let index = try? CatalogIndex(data: data)
        else {
            // The catalog ships inside the app; failing here means a broken build, not a user problem.
            fatalError("catalog.json is missing or invalid in the app bundle")
        }
        self.index = index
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
