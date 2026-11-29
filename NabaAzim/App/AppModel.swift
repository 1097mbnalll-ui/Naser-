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
    /// The home tab's navigation stack, so a section card can open its years.
    var homePath: [Route] = []

    init() {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let index = try? CatalogIndex(data: data)
        else {
            // The catalog ships inside the app; failing here means a broken build, not a user problem.
            fatalError("catalog.json is missing or invalid in the app bundle")
        }
        self.index = index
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
}
