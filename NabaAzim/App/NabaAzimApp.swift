import SwiftData
import SwiftUI
import UIKit

@main
struct NabaAzimApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var app = AppModel()
    @State private var player = PlayerService()
    @State private var location = LocationStore()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        SiteChrome.apply()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                // New recordings arrive from the site: check on launch and whenever the app comes back.
                .task { await app.refreshCatalog() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await app.refreshCatalog() } }
                }
                .environment(app)
                .environment(player)
                .environment(appDelegate.downloads)
                .environment(location)
                // The app is Arabic only: keep it right-to-left even on a device set to another language.
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
                .tint(Theme.tint)
                .font(.ui(.body))
                .foregroundStyle(Theme.ink)
        }
        .modelContainer(for: [ListeningRecord.self, FavoriteTrack.self, Bookmark.self, DailyListening.self, Playlist.self])
    }
}

/// Only needed so background downloads can finish while the app is not running.
final class AppDelegate: NSObject, UIApplicationDelegate {
    @MainActor lazy var downloads = DownloadManager()

    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        guard identifier == DownloadManager.sessionID else { completionHandler(); return }
        MainActor.assumeIsolated {
            downloads.backgroundCompletion = completionHandler
        }
    }
}
