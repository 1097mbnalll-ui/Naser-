import Foundation

/// Prayer times, the Umm al-Qura way (as on the website): Fajr at 18.5°, Asr with shadow factor 1,
/// Isha 90 minutes after Maghrib (120 in Ramadan). Pure maths, no network.
public struct PrayerTimes: Sendable, Equatable {
    public struct Coordinate: Sendable, Equatable, Codable {
        public var latitude: Double
        public var longitude: Double
        public var name: String
        public init(latitude: Double, longitude: Double, name: String) {
            self.latitude = latitude
            self.longitude = longitude
            self.name = name
        }
        /// The default until the listener shares a location.
        public static let riyadh = Coordinate(latitude: 24.7136, longitude: 46.6753, name: "الرياض")
    }

    public enum Prayer: String, CaseIterable, Sendable {
        case fajr, sunrise, dhuhr, asr, maghrib, isha
        public var arabic: String {
            switch self {
            case .fajr: "الفجر"
            case .sunrise: "الشروق"
            case .dhuhr: "الظهر"
            case .asr: "العصر"
            case .maghrib: "المغرب"
            case .isha: "العشاء"
            }
        }
    }

    public var fajr: Date
    public var sunrise: Date
    public var dhuhr: Date
    public var asr: Date
    public var maghrib: Date
    public var isha: Date

    public func time(_ p: Prayer) -> Date {
        switch p {
        case .fajr: fajr
        case .sunrise: sunrise
        case .dhuhr: dhuhr
        case .asr: asr
        case .maghrib: maghrib
        case .isha: isha
        }
    }

    /// The next prayer after `date` (sunrise excluded), if it is still today.
    public func next(after date: Date) -> Prayer? {
        [Prayer.fajr, .dhuhr, .asr, .maghrib, .isha].first { time($0) > date }
    }

    public static func compute(for date: Date, at c: Coordinate, timeZone: TimeZone = .current, ramadan: Bool = false) -> PrayerTimes {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let d = cal.dateComponents([.year, .month, .day], from: date)
        let tz = Double(timeZone.secondsFromGMT(for: date)) / 3600
        let lat = c.latitude, lng = c.longitude

        let jDate = julian(d.year!, d.month!, d.day!) - lng / (15 * 24)

        func sun(_ jd: Double) -> (decl: Double, eqt: Double) {
            let D = jd - 2451545.0
            let g = fixA(357.529 + 0.98560028 * D)
            let q = fixA(280.459 + 0.98564736 * D)
            let L = fixA(q + 1.915 * sinD(g) + 0.020 * sinD(2 * g))
            let e = 23.439 - 0.00000036 * D
            let RA = rtd(atan2(cosD(e) * sinD(L), cosD(L))) / 15
            return (rtd(asin(sinD(e) * sinD(L))), q / 15 - fixH(RA))
        }
        func mid(_ t: Double) -> Double { fixH(12 - sun(jDate + t).eqt) }
        func at(_ angle: Double, _ t: Double, ccw: Bool = false) -> Double {
            let decl = sun(jDate + t).decl
            let v = (-sinD(angle) - sinD(decl) * sinD(lat)) / (cosD(decl) * cosD(lat))
            let tt = rtd(acos(max(-1, min(1, v)))) / 15
            return mid(t) + (ccw ? -tt : tt)
        }
        func asrT(_ t: Double) -> Double {
            let decl = sun(jDate + t).decl
            return at(-rtd(atan(1 / (1 + tanD(abs(lat - decl))))), t)
        }
        func adj(_ x: Double) -> Double { x + tz - lng / 15 }

        let maghrib = adj(at(0.833, 18 / 24))
        let hours = (
            fajr: adj(at(18.5, 5 / 24, ccw: true)),
            sunrise: adj(at(0.833, 6 / 24, ccw: true)),
            dhuhr: adj(mid(12 / 24)),
            asr: adj(asrT(13 / 24)),
            maghrib: maghrib,
            isha: maghrib + (ramadan ? 2 : 1.5)
        )
        let midnight = cal.startOfDay(for: date)
        func clock(_ h: Double) -> Date { midnight.addingTimeInterval((h * 3600).rounded()) }
        return PrayerTimes(fajr: clock(hours.fajr), sunrise: clock(hours.sunrise), dhuhr: clock(hours.dhuhr),
                           asr: clock(hours.asr), maghrib: clock(hours.maghrib), isha: clock(hours.isha))
    }

    // MARK: Maths

    private static func dtr(_ x: Double) -> Double { x * .pi / 180 }
    private static func rtd(_ x: Double) -> Double { x * 180 / .pi }
    private static func sinD(_ x: Double) -> Double { sin(dtr(x)) }
    private static func cosD(_ x: Double) -> Double { cos(dtr(x)) }
    private static func tanD(_ x: Double) -> Double { tan(dtr(x)) }
    private static func fixA(_ a: Double) -> Double { a - 360 * floor(a / 360) }
    private static func fixH(_ a: Double) -> Double { a - 24 * floor(a / 24) }
    private static func julian(_ year: Int, _ month: Int, _ day: Int) -> Double {
        var y = Double(year), m = Double(month)
        if m <= 2 { y -= 1; m += 12 }
        let A = floor(y / 100), B = 2 - A + floor(A / 4)
        return floor(365.25 * (y + 4716)) + floor(30.6001 * (m + 1)) + Double(day) + B - 1524.5
    }
}

extension ArabicText {
    /// 17:06 → «٥:٠٦ م».
    public static func clockTime(_ date: Date, timeZone: TimeZone = .current) -> String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let h = cal.component(.hour, from: date), m = cal.component(.minute, from: date)
        let h12 = h % 12 == 0 ? 12 : h % 12
        return digits(String(format: "%d:%02d", h12, m)) + (h < 12 ? " ص" : " م")
    }
}
