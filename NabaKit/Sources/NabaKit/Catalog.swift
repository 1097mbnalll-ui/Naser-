import Foundation

/// The bundled catalog, produced by `tools/build_catalog.py` from the website's data.
public struct Catalog: Codable, Sendable {
    public var version: Int
    public var generatedAt: String
    public var source: String
    /// The 114 surah names in mushaf order (index 0 = الفاتحة).
    public var surahNames: [String]
    /// Number of ayat of each surah, in mushaf order.
    public var surahAyat: [Int]?
    /// Numbers of the Madani surahs; all others are Makki.
    public var madani: [Int]?
    public var collections: [CatalogCollection]

    public static func decode(from data: Data) throws -> Catalog {
        try JSONDecoder().decode(Catalog.self, from: data)
    }
}

public struct CatalogCollection: Codable, Sendable, Identifiable, Hashable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        /// ليالي رمضان: one track (or more) per night.
        case ramadan
        /// الفروض: Fajr, Maghrib and Isha prayers.
        case fard
        /// الإصدارات: published albums.
        case release
        /// A full Ramadan mushaf, one track per surah.
        case mushaf
        /// Everything else (older uploads).
        case misc
    }

    public var id: String
    public var kind: Kind
    public var title: String
    public var year: Int?
    public var summary: String?
    public var sourceName: String?
    public var sourceURL: String?
    public var tracks: [Track]

    // Identity is the id: hashing every track on each navigation would be wasteful.
    public static func == (a: CatalogCollection, b: CatalogCollection) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }

    /// Number of distinct nights (Ramadan) in this collection.
    public var nightCount: Int { Set(tracks.compactMap(\.night)).count }
    public var totalSeconds: Int { tracks.reduce(0) { $0 + $1.duration } }
}

public struct Track: Codable, Sendable, Identifiable, Hashable {
    public var id: String
    public var url: String
    /// Seconds.
    public var duration: Int
    /// Surah numbers (1…114) recited in this track, in order.
    public var surahs: [Int]
    public var title: String
    public var subtitle: String?
    public var night: Int?
    public var nightTo: Int?
    /// «التراويح» or «التهجد» when a night has more than one recording.
    public var part: String?
    /// «الفجر»، «المغرب» or «العشاء».
    public var prayer: String?
    public var hijriDay: Int?
    public var hijriMonth: Int?
    public var year: Int?
    public var chapters: [Chapter]?
    public var videoURL: String?
    public var isVideo: Bool?
    /// A recitation that exists only on YouTube. It plays in YouTube's own embedded player
    /// (YouTube's terms do not allow taking the sound out), so it cannot be downloaded.
    public var youtubeID: String?

    public var streamURL: URL? { URL(string: url) }
    public var isYouTube: Bool { youtubeID != nil }

    /// The chapter that is playing at `time` seconds.
    public func chapterIndex(at time: Double) -> Int? {
        guard let chapters, !chapters.isEmpty else { return nil }
        var found: Int?
        for (i, c) in chapters.enumerated() where Double(c.start) <= time + 0.5 { found = i }
        return found ?? 0
    }

    /// Where a surah starts inside this track (0 when unknown or at the start).
    public func start(ofSurah surah: Int) -> Int {
        chapters?.first(where: { $0.surah == surah })?.start ?? 0
    }
}

public struct Chapter: Codable, Sendable, Hashable {
    public var start: Int
    public var title: String
    public var surah: Int?
    public var approximate: Bool
}

/// A track together with the collection it belongs to and where to start playing.
public struct TrackRef: Hashable, Sendable, Identifiable {
    public var track: Track
    public var collection: CatalogCollection
    public var startAt: Int

    public init(track: Track, collection: CatalogCollection, startAt: Int = 0) {
        self.track = track
        self.collection = collection
        self.startAt = startAt
    }

    public var id: String { "\(track.id)@\(startAt)" }
    public var year: Int? { track.year ?? collection.year }

    // Hash and compare by identity only: collections are large.
    public static func == (a: TrackRef, b: TrackRef) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}
