import Foundation

/// Fast lookups over the catalog. Built once at launch; immutable afterwards.
public final class CatalogIndex: Sendable {
    public let catalog: Catalog
    private let tracksByID: [String: TrackRef]
    private let bySurah: [Int: [TrackRef]]

    public init(catalog: Catalog) {
        self.catalog = catalog
        var ids: [String: TrackRef] = [:]
        var surahs: [Int: [TrackRef]] = [:]
        for col in catalog.collections {
            for t in col.tracks {
                ids[t.id] = TrackRef(track: t, collection: col)
                for s in t.surahs {
                    surahs[s, default: []].append(TrackRef(track: t, collection: col, startAt: t.start(ofSurah: s)))
                }
            }
        }
        tracksByID = ids
        bySurah = surahs.mapValues { refs in
            refs.sorted { ($0.year ?? 0, $0.track.duration) > ($1.year ?? 0, $1.track.duration) }
        }
    }

    public convenience init(data: Data) throws {
        self.init(catalog: try Catalog.decode(from: data))
    }

    // MARK: Lookups

    public var surahNames: [String] { catalog.surahNames }

    public func surahName(_ n: Int) -> String {
        (1...surahNames.count).contains(n) ? surahNames[n - 1] : ArabicText.digits(n)
    }

    public func ref(trackID: String) -> TrackRef? { tracksByID[trackID] }

    /// «مكية · ٢٨٦ آية»
    public func surahInfo(_ n: Int) -> String? {
        guard let ayat = catalog.surahAyat, (1...ayat.count).contains(n) else { return nil }
        let kind = (catalog.madani ?? []).contains(n) ? "مدنية" : "مكية"
        return "\(kind) · \(ArabicText.count(ayat[n - 1], .ayah))"
    }

    public func isMadani(_ n: Int) -> Bool { (catalog.madani ?? []).contains(n) }

    /// Every track, for "what is new" comparisons.
    public var allTrackIDs: Set<String> { Set(tracksByID.keys) }

    public var trackCount: Int { tracksByID.count }

    public var yearRange: ClosedRange<Int>? {
        let years = catalog.collections.compactMap(\.year)
        guard let lo = years.min(), let hi = years.max() else { return nil }
        return lo...hi
    }

    /// Collections of one kind, newest year first.
    public func collections(_ kind: CatalogCollection.Kind) -> [CatalogCollection] {
        catalog.collections
            .filter { $0.kind == kind }
            .sorted { ($0.year ?? 0) > ($1.year ?? 0) }
    }

    /// «التراويح» on the home screen: Ramadan nights, newest first.
    public var ramadanYears: [CatalogCollection] { collections(.ramadan).filter { $0.nightCount > 0 } }

    /// «الفروض»: one entry per year (some years are split over several uploads).
    public var fardYears: [CatalogCollection] { collections(.fard) }

    /// «الإصدارات»: every released album as its own item, newest first.
    public var releases: [TrackRef] {
        collections(.release)
            .flatMap { col in col.tracks.map { TrackRef(track: $0, collection: col) } }
            .sorted { ($0.year ?? 0) > ($1.year ?? 0) }
    }

    /// Every recitation that contains a surah, starting at that surah, newest first.
    public func recitations(ofSurah surah: Int) -> [TrackRef] { bySurah[surah] ?? [] }

    /// Surahs with at least one recitation, with their counts, in mushaf order.
    public var surahCounts: [(surah: Int, count: Int)] {
        (1...114).compactMap { s in
            let n = bySurah[s]?.count ?? 0
            return n > 0 ? (s, n) : nil
        }
    }

    /// Recordings of one Ramadan night across all years, newest first.
    /// Several parts of the same night and year (تراويح، تهجد) stay next to each other.
    public func night(_ n: Int) -> [TrackRef] {
        ramadanYears.flatMap { col in
            col.tracks
                .filter { t in t.night == n || (t.night.map { $0 <= n } ?? false) && (t.nightTo.map { $0 >= n } ?? false) }
                .map { TrackRef(track: $0, collection: col) }
        }
    }

    /// Years that have a recording of this night.
    public func yearsWith(night n: Int) -> [Int] {
        var seen = Set<Int>(), out: [Int] = []
        for r in night(n) { if let y = r.year, seen.insert(y).inserted { out.append(y) } }
        return out
    }

    /// Fard recordings of one prayer («الفجر»…), newest year first.
    public func prayers(_ prayer: String) -> [TrackRef] {
        fardYears.flatMap { col in
            col.tracks.filter { $0.prayer == prayer }.map { TrackRef(track: $0, collection: col) }
        }
    }
}
