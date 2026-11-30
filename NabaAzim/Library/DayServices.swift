import CoreLocation
import Foundation
import NabaKit
import Observation

/// Where the listener is, for prayer times. Riyadh until they choose to share their location.
/// The location stays on the device: it is only used to compute times.
@MainActor
@Observable
final class LocationStore: NSObject, CLLocationManagerDelegate {
    private(set) var coordinate: PrayerTimes.Coordinate
    private(set) var isLocating = false
    private(set) var denied = false

    @ObservationIgnored private let manager = CLLocationManager()
    private static let key = "prayerLocation"

    override init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(PrayerTimes.Coordinate.self, from: data) {
            coordinate = saved
        } else {
            coordinate = .riyadh
        }
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    /// Asks once, only when the listener taps «استخدم موقعي».
    func useMyLocation() {
        isLocating = true
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: denied = true; isLocating = false
        default: manager.requestLocation()
        }
    }

    func useRiyadh() { save(.riyadh) }

    private func save(_ c: PrayerTimes.Coordinate) {
        coordinate = c
        if let data = try? JSONEncoder().encode(c) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    /// Today's times here, with Ramadan's later Isha.
    func times(on date: Date = .now) -> PrayerTimes {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = .current
        let ramadan = hijri.component(.month, from: date) == 9
        return PrayerTimes.compute(for: date, at: coordinate, timeZone: .current, ramadan: ramadan)
    }

    // MARK: CLLocationManagerDelegate (called on the main thread: the manager was made there)

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            guard isLocating else { return }
            switch status {
            case .authorizedWhenInUse, .authorizedAlways: self.manager.requestLocation()
            case .denied, .restricted: denied = true; isLocating = false
            default: break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        // Rounded to about a kilometre: precise enough for prayer times, no more.
        let lat = (l.coordinate.latitude * 100).rounded() / 100
        let lng = (l.coordinate.longitude * 100).rounded() / 100
        MainActor.assumeIsolated {
            save(.init(latitude: lat, longitude: lng, name: "موقعك"))
            isLocating = false
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { isLocating = false }
    }
}

/// Shared lists travel as a link the app opens: nabaazim://list?name=…&ids=…
enum PlaylistLink {
    static func url(name: String, trackIDs: [String]) -> URL? {
        var c = URLComponents()
        c.scheme = "nabaazim"
        c.host = "list"
        c.queryItems = [URLQueryItem(name: "name", value: name),
                        URLQueryItem(name: "ids", value: trackIDs.joined(separator: ","))]
        return c.url
    }

    static func parse(_ url: URL) -> (name: String, ids: [String])? {
        guard url.scheme == "nabaazim", url.host == "list",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        let name = items.first { $0.name == "name" }?.value ?? "قائمة مشاركة"
        let ids = (items.first { $0.name == "ids" }?.value ?? "").split(separator: ",").map(String.init)
        return ids.isEmpty ? nil : (name, ids)
    }
}

/// Everything the listener made, as one JSON file: «نسخة احتياطية».
struct Backup: Codable {
    struct Record: Codable { var id: String; var position: Double; var duration: Double; var updatedAt: Date; var playCount: Int }
    struct Mark: Codable { var id: String; var time: Double; var createdAt: Date }
    struct List: Codable { var name: String; var ids: [String]; var createdAt: Date }
    struct Day: Codable { var day: String; var seconds: Double }

    var version = 1
    var favorites: [String]
    var records: [Record]
    var bookmarks: [Mark]
    var playlists: [List]
    var days: [Day]
    var wirdGoal: Int
}
