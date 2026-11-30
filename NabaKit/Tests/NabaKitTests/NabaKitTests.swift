import Foundation
import Testing
@testable import NabaKit

/// The real bundled catalog, read from the app's Resources folder.
private let index: CatalogIndex = {
    let url = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("NabaAzim/Resources/catalog.json")
    return try! CatalogIndex(data: Data(contentsOf: url))
}()

@Suite("Arabic text")
struct ArabicTextTests {
    @Test func digits() {
        #expect(ArabicText.digits(1444) == "١٤٤٤")
        #expect(ArabicText.westernDigits("ليلة ٢٧") == "ليلة 27")
    }

    @Test func counting() {
        #expect(ArabicText.count(1, .night) == "ليلة واحدة")
        #expect(ArabicText.count(2, .night) == "ليلتان")
        #expect(ArabicText.count(3, .night) == "٣ ليالٍ")
        #expect(ArabicText.count(29, .night) == "٢٩ ليلة")
        #expect(ArabicText.count(135, .prayer) == "١٣٥ صلاة")
    }

    @Test func normalizeIgnoresMarksAndHamza() {
        #expect(ArabicText.normalize("آلِ عِمْرَانَ") == ArabicText.normalize("ال عمران"))
        #expect(ArabicText.normalize("الليلة") == "الليله")
    }

    @Test func durations() {
        #expect(ArabicText.shortDuration(seconds: 2292) == "٣٨ د")
        #expect(ArabicText.shortDuration(seconds: 6540) == "ساعة و٤٩ د")
        #expect(ArabicText.clock(1450.4) == "٢٤:١٠")
    }

    @Test func ordinals() {
        #expect(ArabicText.ordinalFeminine(7) == "السابعة")
        #expect(ArabicText.ordinalFeminine(27) == "السابعة والعشرون")
        #expect(ArabicText.ordinalFeminine(11) == "الحادية عشرة")
    }
}

@Suite("Catalog")
struct CatalogTests {
    @Test func loads() {
        #expect(index.trackCount > 1000)
        #expect(index.surahNames.count == 114)
        #expect(!index.ramadanYears.isEmpty)
        #expect(!index.fardYears.isEmpty)
        #expect(!index.releases.isEmpty)
    }

    @Test func everyURLIsValid() {
        for c in index.catalog.collections { for t in c.tracks { #expect(t.streamURL != nil, "\(t.id)") } }
    }

    @Test func weekdayFromHijriDate() {
        // Days the recordings' own captions name.
        #expect(ArabicText.weekday(year: 1445, month: 5, day: 8) == "الأربعاء")
        #expect(ArabicText.weekday(year: 1444, month: 12, day: 10) == "الأربعاء")
        #expect(ArabicText.weekday(year: 1431, month: 6, day: 21) == "الجمعة")
        #expect(ArabicText.weekday(year: 1438, month: 6, day: 13) == "الأحد")
        #expect(ArabicText.weekday(year: 1440, month: 13, day: 1) == nil)
    }

    @Test func formerYouTubeNightsPlayAsAudio() {
        let all = index.catalog.collections.flatMap(\.tracks)
        #expect(all.filter(\.isYouTube).isEmpty)
        let audio = all.filter { $0.id.contains(".x") }
        #expect(audio.count == 84)
        for t in audio {
            #expect(t.url.hasPrefix("https://github.com/1097mbnalll-ui/qatami/releases/download/ramadan-audio/"), "\(t.id)")
            #expect(t.url.hasSuffix("/\(t.id).m4a"), "\(t.id)")
            #expect(t.duration > 600, "\(t.id)")
        }
    }

    @Test func night27HasTwelveYears() {
        #expect(index.yearsWith(night: 27).count == 12)
        #expect(index.yearsWith(night: 27).first == 1444)
    }

    @Test func kahfStartsAtTheSurah() {
        let kahf = index.recitations(ofSurah: 18)
        #expect(kahf.count >= 10)
        // 1440 night 18 has al-Kahf after al-Isra
        let mid = kahf.first { $0.track.id == "r1440.n18" }
        #expect((mid?.startAt ?? 0) > 1000)
    }

    @Test func chapterAtTime() throws {
        let t = try #require(index.ref(trackID: "r1444.n07")?.track)
        #expect(t.chapterIndex(at: 10) == 0)
        #expect(t.chapterIndex(at: 1450) == 1)   // المائدة
        #expect(t.chapterIndex(at: 2200) == 2)   // الدعاء
    }
}

@Suite("Listening moment")
struct MomentTests {
    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        var c = DateComponents(); c.year = y; c.month = m; c.day = d; c.hour = h; c.minute = min
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Riyadh")!
        return cal.date(from: c)!
    }
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!

    @Test func ramadanNightStartsAtMaghrib() {
        // Find a Ramadan 26 in the Umm al-Qura calendar, then check the evening is night 27.
        var hijri = Calendar(identifier: .islamicUmmAlQura); hijri.timeZone = riyadh
        var c = DateComponents(); c.year = 1448; c.month = 9; c.day = 26; c.hour = 12
        let noon = hijri.date(from: c)!
        let evening = noon.addingTimeInterval(8 * 3600) // 20:00
        #expect(ListeningMoment(date: noon, timeZone: riyadh).ramadanNight == 26)
        #expect(ListeningMoment(date: evening, timeZone: riyadh).ramadanNight == 27)
    }

    @Test func fridayWindow() {
        // 2026-11-26 is a Thursday.
        #expect(ListeningMoment(date: date(2026, 11, 26, 12), timeZone: riyadh).isFridayWindow == false)
        #expect(ListeningMoment(date: date(2026, 11, 26, 20), timeZone: riyadh).isFridayWindow == true)
        #expect(ListeningMoment(date: date(2026, 11, 27, 10), timeZone: riyadh).isFridayWindow == true)
        #expect(ListeningMoment(date: date(2026, 11, 27, 19), timeZone: riyadh).isFridayWindow == false)
    }

    @Test func periods() {
        #expect(ListeningMoment(date: date(2026, 11, 29, 5), timeZone: riyadh).period == .afterFajr)
        #expect(ListeningMoment(date: date(2026, 11, 29, 21), timeZone: riyadh).period == .afterIsha)
        #expect(ListeningMoment(date: date(2026, 11, 29, 23), timeZone: riyadh).period == .beforeSleep)
    }

    @Test func suggestionsAreNeverEmpty() {
        for h in [5, 12, 18, 20, 23] {
            let s = SuggestionEngine.suggest(for: ListeningMoment(date: date(2026, 11, 29, h), timeZone: riyadh), in: index)
            #expect(!s.items.isEmpty, "hour \(h)")
        }
    }

    @Test func beforeSleepStartsWithAlMulk() {
        let s = SuggestionEngine.suggest(for: ListeningMoment(date: date(2026, 11, 29, 23), timeZone: riyadh), in: index)
        #expect(s.items.first?.ref.track.surahs.contains(67) == true)
    }
}

@Suite("Search")
struct SearchTests {
    @Test func surahByName() {
        let r = SearchEngine.search("الكهف", in: index)
        #expect(r.topSurah == 18)
        #expect(!r.ramadan.isEmpty)
    }

    @Test func surahWithoutHamzaOrAl() {
        #expect(SearchEngine.search("ال عمران", in: index).topSurah == 3)
        #expect(SearchEngine.search("كهف", in: index).topSurah == 18)
    }

    @Test func nightAndYear() {
        let r = SearchEngine.search("ليلة ٢٧ 1440", in: index)
        #expect(!r.ramadan.isEmpty)
        #expect(r.ramadan.allSatisfy { $0.track.night == 27 && $0.year == 1440 })
    }

    @Test func prayerFilter() {
        let r = SearchEngine.search("فجر", in: index)
        #expect(!r.prayers.isEmpty)
        #expect(r.prayers.allSatisfy { $0.track.prayer == "الفجر" })
    }

    @Test func yearOnlyListsCollections() {
        #expect(!SearchEngine.search("١٤٤٤", in: index).collections.isEmpty)
    }
}

@Suite("Nafahat")
struct NafahatTests {
    private let clips: [Nafha] = {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("NabaAzim/Resources/nafahat.json")
        return try! Nafha.decodeList(from: Data(contentsOf: url))
    }()

    @Test func loadsAndLinksToFullRecitations() {
        #expect(clips.count >= 40)
        for c in clips {
            if let id = c.trackID { #expect(index.ref(trackID: id) != nil, "\(c.id) → \(id)") }
        }
    }

    @Test func wordTimingsMatchWords() {
        for c in clips { for a in c.ayat {
            #expect(a.words.count == a.text.split(separator: " ").count, "\(c.id) ayah \(a.number)")
        } }
    }

    @Test func followsTime() throws {
        let c = try #require(clips.first)
        #expect(c.ayahIndex(at: 0) == 0)
        if c.ayat.count > 1 { #expect(c.ayahIndex(at: c.ayat[1].start + 0.1) == 1) }
        #expect(c.wordIndex(at: 0, inAyah: 0) == 0)
    }
}

@Suite("Prayer times and wird")
struct PrayerAndWirdTests {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        var c = DateComponents(); c.year = y; c.month = m; c.day = d; c.hour = h
        var cal = Calendar(identifier: .gregorian); cal.timeZone = riyadh
        return cal.date(from: c)!
    }

    @Test func riyadhTimesAreInOrderAndPlausible() {
        let p = PrayerTimes.compute(for: date(2026, 11, 30), at: .riyadh, timeZone: riyadh)
        let order = [p.fajr, p.sunrise, p.dhuhr, p.asr, p.maghrib, p.isha]
        #expect(order == order.sorted())
        var cal = Calendar(identifier: .gregorian); cal.timeZone = riyadh
        func hm(_ d: Date) -> Int { cal.component(.hour, from: d) * 60 + cal.component(.minute, from: d) }
        // Late November in Riyadh: Fajr ≈ 05:00, Dhuhr ≈ 11:40, Maghrib ≈ 17:05.
        #expect((270...330).contains(hm(p.fajr)))
        #expect((680...720).contains(hm(p.dhuhr)))
        #expect((1005...1050).contains(hm(p.maghrib)))
        #expect(hm(p.isha) - hm(p.maghrib) == 90)
    }

    @Test func ramadanIshaIsTwoHoursAfterMaghrib() {
        let p = PrayerTimes.compute(for: date(2026, 11, 30), at: .riyadh, timeZone: riyadh, ramadan: true)
        #expect(p.isha.timeIntervalSince(p.maghrib) == 7200)
    }

    @Test func momentUsesRealMaghrib() {
        let p = PrayerTimes.compute(for: date(2026, 11, 30), at: .riyadh, timeZone: riyadh)
        let justAfter = p.maghrib.addingTimeInterval(60)
        #expect(ListeningMoment(date: justAfter, timeZone: riyadh, prayers: p).period == .afterMaghrib)
        let afterIsha = p.isha.addingTimeInterval(600)
        #expect(ListeningMoment(date: afterIsha, timeZone: riyadh, prayers: p).period == .afterIsha)
    }

    @Test func streakCountsDaysThatReachedTheGoal() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = riyadh
        let today = date(2026, 11, 30)
        let s: [String: Double] = [
            Wird.dayKey(today, calendar: cal): 600,                                              // not yet
            Wird.dayKey(cal.date(byAdding: .day, value: -1, to: today)!, calendar: cal): 1500,  // done
            Wird.dayKey(cal.date(byAdding: .day, value: -2, to: today)!, calendar: cal): 1300,  // done
            Wird.dayKey(cal.date(byAdding: .day, value: -3, to: today)!, calendar: cal): 100,   // broken
        ]
        #expect(Wird.streak(seconds: s, goalMinutes: 20, today: today, calendar: cal) == 2)
    }

    @Test func surahInfo() {
        #expect(index.surahInfo(2) == "مدنية · ٢٨٦ آية")
        #expect(index.surahInfo(18) == "مكية · ١١٠ آية")
        #expect(index.surahInfo(1) == "مكية · ٧ آيات")
    }
}
