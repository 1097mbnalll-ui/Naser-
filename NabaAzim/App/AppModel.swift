import Foundation
import NabaKit
import Observation

/// App-wide state: the catalog and what the UI is presenting.
@MainActor
@Observable
final class AppModel {
    let index: CatalogIndex
    var isShowingNowPlaying = false

    init() {
        guard let url = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let index = try? CatalogIndex(data: data)
        else {
            // The catalog ships inside the app; failing here means a broken build, not a user problem.
            fatalError("catalog.json is missing or invalid in the app bundle")
        }
        self.index = index
    }
}

/// Everything a NavigationStack can push.
enum Route: Hashable {
    case collection(CatalogCollection)
    case allCollections(CatalogCollection.Kind)
    case surah(Int)
    case surahs
}
