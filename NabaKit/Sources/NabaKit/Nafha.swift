import Foundation

/// «نفحة»: a short clip of a few ayat, with the start time of every word and التفسير الميسر.
public struct Nafha: Codable, Sendable, Identifiable, Hashable {
    public struct Ayah: Codable, Sendable, Hashable {
        public var number: Int
        /// Seconds from the start of the clip.
        public var start: Double
        public var text: String
        /// Start time of each word, in the same order as the words of `text`.
        public var words: [Double]
        public var tafsir: String
    }

    public var id: String
    public var surah: String
    /// «٥٢–٥٧»
    public var range: String
    public var source: String
    public var duration: Double
    public var audioURL: String
    /// The full recitation this clip was cut from, and where.
    public var trackID: String?
    public var offset: Double
    public var added: String?
    public var ayat: [Ayah]

    public static func decodeList(from data: Data) throws -> [Nafha] {
        try JSONDecoder().decode([Nafha].self, from: data)
    }

    /// Index of the ayah being recited at `time`.
    public func ayahIndex(at time: Double) -> Int {
        var found = 0
        for (i, a) in ayat.enumerated() where a.start <= time + 0.05 { found = i }
        return found
    }

    /// Index of the word being recited at `time` inside ayah `i`, or nil before the first word.
    public func wordIndex(at time: Double, inAyah i: Int) -> Int? {
        guard ayat.indices.contains(i) else { return nil }
        var found: Int?
        for (w, t) in ayat[i].words.enumerated() where t <= time + 0.05 { found = w }
        return found
    }
}
