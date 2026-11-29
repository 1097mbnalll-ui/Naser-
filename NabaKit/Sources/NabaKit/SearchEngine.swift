import Foundation

/// One search box for everything: «الكهف»، «١٤٤٤»، «1440»، «ليلة ٢٧»، «فجر»، or combinations
/// such as «ليلة ٢٧ ١٤٤٠» or «فجر الكهف». Ignores tashkeel and hamza forms.
public enum SearchEngine {
    public struct Results: Sendable {
        /// The best single answer, shown large at the top («سورة الكهف · ٢٠ تلاوة»).
        public var topSurah: Int?
        public var collections: [CatalogCollection] = []
        public var ramadan: [TrackRef] = []
        public var prayers: [TrackRef] = []
        public var other: [TrackRef] = []

        public var isEmpty: Bool {
            topSurah == nil && collections.isEmpty && ramadan.isEmpty && prayers.isEmpty && other.isEmpty
        }
    }

    struct Query {
        var year: Int?
        var night: Int?
        var prayer: String?
        var surahs: [Int] = []
        var words: [String] = []
    }

    static func parse(_ text: String, surahNames: [String]) -> Query {
        var q = Query()
        var rest = ArabicText.normalize(text)

        // «ليله ٢٧» / «الليله 27»
        if let m = rest.firstMatch(of: /(ال)?ليل[هة]\s*(\d{1,2})/) {
            q.night = Int(m.output.2)
            rest.removeSubrange(m.range)
        }
        // a Hijri year
        if let m = rest.firstMatch(of: /\b(14[0-9]{2})\b/) {
            q.year = Int(m.output.1)
            rest.removeSubrange(m.range)
        }
        // a lone number 1…30 means a night
        if q.night == nil, let m = rest.firstMatch(of: /\b([1-9]|[12][0-9]|30)\b/) {
            q.night = Int(m.output.1)
            rest.removeSubrange(m.range)
        }
        let prayers = [("فجر", "الفجر"), ("مغرب", "المغرب"), ("عشا", "العشاء")]
        for (key, value) in prayers where rest.contains(key) {
            q.prayer = value
            rest = rest.replacingOccurrences(of: "ال" + key, with: " ").replacingOccurrences(of: key, with: " ")
            rest = rest.replacingOccurrences(of: "ء", with: " ")
        }
        for word in ["سوره", "سورة", "رمضان", "تراويح", "التراويح", "صلاه"] {
            rest = rest.replacingOccurrences(of: word, with: " ")
        }

        let names = surahNames.map(ArabicText.normalize)
        let bare = names.map { $0.hasPrefix("ال") ? String($0.dropFirst(2)) : $0 }
        let tokens = rest.split(whereSeparator: { $0 == " " || $0 == "،" || $0 == "," }).map(String.init)
        var leftovers: [String] = []
        var i = 0
        while i < tokens.count {
            // try two-word names first («ال عمران»)
            if i + 1 < tokens.count, let s = match(tokens[i] + " " + tokens[i + 1], names, bare) {
                q.surahs.append(s); i += 2; continue
            }
            if let s = match(tokens[i], names, bare) { q.surahs.append(s) } else { leftovers.append(tokens[i]) }
            i += 1
        }
        q.words = leftovers.filter { $0.count >= 2 }
        return q
    }

    private static func match(_ token: String, _ names: [String], _ bare: [String]) -> Int? {
        let t = token.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return nil }
        if let i = names.firstIndex(of: t) ?? bare.firstIndex(of: t) { return i + 1 }
        // prefixes only for 3+ letters, to avoid «ق» matching everything
        guard t.count >= 3 else { return nil }
        if let i = names.firstIndex(where: { $0.hasPrefix(t) }) ?? bare.firstIndex(where: { $0.hasPrefix(t) }) { return i + 1 }
        return nil
    }

    public static func search(_ text: String, in index: CatalogIndex, limit: Int = 60) -> Results {
        let q = parse(text, surahNames: index.surahNames)
        var r = Results()
        guard q.year != nil || q.night != nil || q.prayer != nil || !q.surahs.isEmpty || !q.words.isEmpty else { return r }

        if q.surahs.count == 1, q.year == nil, q.night == nil, q.prayer == nil { r.topSurah = q.surahs[0] }

        // Candidates
        var refs: [TrackRef]
        if let s = q.surahs.first {
            refs = index.recitations(ofSurah: s)
        } else if let n = q.night {
            refs = index.night(n)
        } else if let p = q.prayer {
            refs = index.prayers(p)
        } else {
            refs = index.catalog.collections.flatMap { c in c.tracks.map { TrackRef(track: $0, collection: c) } }
        }

        refs = refs.filter { ref in
            if let y = q.year, ref.year != y { return false }
            if let n = q.night, !(ref.track.night == n) { return false }
            if let p = q.prayer, ref.track.prayer != p { return false }
            if q.surahs.count > 1, !Set(q.surahs).isSubset(of: Set(ref.track.surahs)) { return false }
            if !q.words.isEmpty {
                let hay = ArabicText.normalize(ref.track.title + " " + (ref.track.subtitle ?? "") + " " + ref.collection.title)
                if !q.words.allSatisfy({ hay.contains($0) }) { return false }
            }
            return true
        }

        if let y = q.year, q.surahs.isEmpty, q.night == nil, q.prayer == nil, q.words.isEmpty {
            r.collections = index.catalog.collections.filter { $0.year == y }
        }

        for ref in refs.prefix(limit) {
            switch ref.collection.kind {
            case .ramadan: r.ramadan.append(ref)
            case .fard: r.prayers.append(ref)
            default: r.other.append(ref)
            }
        }
        return r
    }
}
