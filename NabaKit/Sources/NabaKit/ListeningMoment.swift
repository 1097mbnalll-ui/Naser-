import Foundation

/// What time it is for a listener: is it a Ramadan night, the Friday window, after Fajr…
/// The Islamic day starts at Maghrib, so «the night of the 27th» begins on the evening of the 26th.
///
/// Prayer times need the listener's location, which the app does not ask for.
/// So the periods use fixed local hours that fit most of the Arab world well enough
/// for suggestions; they are never shown as prayer times.
public struct ListeningMoment: Equatable, Sendable {
    public enum Period: String, Sendable {
        case afterFajr      // 04:00–08:59
        case day            // 09:00–17:59
        case afterMaghrib   // 18:00–19:29
        case afterIsha      // 19:30–21:59
        case beforeSleep    // 22:00–03:59
    }

    public var period: Period
    public var hijriDay: Int
    public var hijriMonth: Int
    public var hijriYear: Int
    /// Set during Ramadan nights and days: the night that is current or just passed.
    public var ramadanNight: Int?
    /// From Thursday Maghrib to Friday Maghrib.
    public var isFridayWindow: Bool
    public var weekday: Int // 1 = Sunday … 7 = Saturday (Gregorian calendar convention)

    public static let maghribHour = 18

    /// With `prayers`, the periods and the start of the Islamic day follow the real prayer times
    /// of the listener's place instead of fixed hours.
    public init(date: Date, timeZone: TimeZone = .current, prayers: PrayerTimes? = nil) {
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = timeZone
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = timeZone

        let hour = greg.component(.hour, from: date)
        let minute = greg.component(.minute, from: date)
        let minutes = hour * 60 + minute
        let afterMaghrib: Bool
        if let p = prayers {
            afterMaghrib = date >= p.maghrib
            if date >= p.fajr && date < p.fajr.addingTimeInterval(4 * 3600) { period = .afterFajr }
            else if date >= p.fajr && date < p.maghrib { period = .day }
            else if date >= p.maghrib && date < p.isha { period = .afterMaghrib }
            else if date >= p.isha && date < p.isha.addingTimeInterval(2.5 * 3600) { period = .afterIsha }
            else { period = .beforeSleep }
        } else {
            switch minutes {
            case 240..<540: period = .afterFajr
            case 540..<1080: period = .day
            case 1080..<1170: period = .afterMaghrib
            case 1170..<1320: period = .afterIsha
            default: period = .beforeSleep
            }
            // After Maghrib, the Islamic date is already tomorrow's.
            afterMaghrib = hour >= Self.maghribHour
        }
        let islamicDate = afterMaghrib ? (greg.date(byAdding: .day, value: 1, to: date) ?? date) : date
        let parts = hijri.dateComponents([.day, .month, .year], from: islamicDate)
        hijriDay = parts.day ?? 1
        hijriMonth = parts.month ?? 1
        hijriYear = parts.year ?? 1448

        // Nights belong to the evening that starts them: night N runs from Maghrib of day N-1 to Fajr of day N.
        // During the day of N we still point at night N (just finished) so the home screen stays useful.
        ramadanNight = hijriMonth == 9 ? hijriDay : nil

        weekday = greg.component(.weekday, from: date)
        let isThursdayEvening = weekday == 5 && afterMaghrib
        let isFridayBeforeMaghrib = weekday == 6 && !afterMaghrib
        isFridayWindow = isThursdayEvening || isFridayBeforeMaghrib
    }

    /// «الخميس ٢٦ رمضان».
    public var hijriLabel: String {
        "\(ArabicText.digits(hijriDay)) \(ArabicText.hijriMonths[max(0, min(11, hijriMonth - 1))])"
    }
}

/// «مقترح لهذا الوقت» on the home screen.
public struct Suggestion: Sendable, Identifiable {
    public var id: String { ref.id }
    /// Small line above the title: «قبل النوم»، «عشائية»، «الليلة ٢٧»…
    public var reason: String
    public var title: String
    public var detail: String
    public var ref: TrackRef
}

public struct Suggestions: Sendable {
    /// Header link text next to «مقترح لهذا الوقت»: «بعد العشاء»، «يوم الجمعة»…
    public var label: String
    public var items: [Suggestion]
}

public enum SuggestionEngine {
    /// Picks up to `limit` recitations that suit the moment. The choice rotates by day,
    /// so the row is different tomorrow but stable while the app is open today.
    public static func suggest(for moment: ListeningMoment, in index: CatalogIndex, limit: Int = 6) -> Suggestions {
        let seed = moment.hijriYear * 400 + moment.hijriMonth * 31 + moment.hijriDay

        if let night = moment.ramadanNight {
            let refs = index.night(night)
            let items = refs.prefix(limit).map { r in
                Suggestion(reason: "الليلة \(ArabicText.digits(night))",
                           title: r.year.map { "رمضان \(ArabicText.digits($0))" } ?? r.collection.title,
                           detail: [r.track.part, r.track.subtitle, ArabicText.shortDuration(seconds: r.track.duration)]
                                .compactMap { $0 }.joined(separator: " · "),
                           ref: r)
            }
            if !items.isEmpty { return Suggestions(label: "ليلة \(ArabicText.digits(night)) من رمضان", items: Array(items)) }
        }

        if moment.isFridayWindow {
            let kahf = index.recitations(ofSurah: 18)
            if !kahf.isEmpty {
                return Suggestions(label: "يوم الجمعة",
                                   items: kahf.prefix(limit).map { item($0, reason: "سورة الكهف", index: index) })
            }
        }

        switch moment.period {
        case .afterFajr:
            return Suggestions(label: "بعد الفجر", items: pick(index.prayers("الفجر"), seed, limit).map { item($0, reason: "فجرية", index: index) })
        case .afterMaghrib:
            return Suggestions(label: "بعد المغرب", items: pick(index.prayers("المغرب") + index.prayers("العشاء"), seed, limit).map { item($0, reason: "من الصلوات الجهرية", index: index) })
        case .afterIsha:
            return Suggestions(label: "بعد العشاء", items: pick(index.prayers("العشاء"), seed, limit).map { item($0, reason: "عشائية", index: index) })
        case .beforeSleep:
            // Surat al-Mulk and as-Sajdah before sleep, then calm short Isha recitations.
            let sleep = (index.recitations(ofSurah: 67).prefix(2) + index.recitations(ofSurah: 32).prefix(1))
                .map { item($0, reason: "قبل النوم", index: index) }
            let rest = pick(index.prayers("العشاء").filter { $0.track.duration < 900 }, seed, limit - sleep.count)
                .map { item($0, reason: "عشائية", index: index) }
            return Suggestions(label: "قبل النوم", items: Array(sleep) + rest)
        case .day:
            let latest = index.fardYears.first.map { col in col.tracks.map { TrackRef(track: $0, collection: col) } } ?? []
            return Suggestions(label: "من الأحدث", items: pick(latest, seed, limit).map { item($0, reason: $0.track.prayer ?? "من الفروض", index: index) })
        }
    }

    private static func item(_ r: TrackRef, reason: String, index: CatalogIndex) -> Suggestion {
        let surahTitle: String
        if r.startAt > 0, let s = r.track.chapters?.first(where: { $0.start == r.startAt })?.surah {
            surahTitle = "سورة " + index.surahName(s)
        } else {
            surahTitle = r.track.title
        }
        let year = r.year.map { ArabicText.digits($0) }
        return Suggestion(reason: reason,
                          title: surahTitle,
                          detail: [year, ArabicText.shortDuration(seconds: r.track.duration)].compactMap { $0 }.joined(separator: " · "),
                          ref: r)
    }

    /// Deterministic daily rotation without randomness.
    private static func pick(_ refs: [TrackRef], _ seed: Int, _ n: Int) -> [TrackRef] {
        guard !refs.isEmpty, n > 0 else { return [] }
        let start = abs(seed * 7919) % refs.count
        let step = refs.count > 1 ? max(1, refs.count / max(n, 1)) : 1
        var out: [TrackRef] = [], seen = Set<String>()
        var i = start
        while out.count < min(n, refs.count) {
            let r = refs[i % refs.count]
            if seen.insert(r.id).inserted { out.append(r) } else { i += 1; continue }
            i += step
        }
        return out
    }
}
