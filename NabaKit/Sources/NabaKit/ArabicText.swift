import Foundation

/// Arabic display and matching helpers.
public enum ArabicText {
    private static let easternDigits: [Character] = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"]

    /// 1444 → «١٤٤٤».
    public static func digits(_ value: Int) -> String { digits(String(value)) }

    public static func digits(_ text: String) -> String {
        String(text.map { ch in
            if let v = ch.wholeNumberValue, ch.isASCII { return easternDigits[v] }
            return ch
        })
    }

    /// «١٤٤٤» → «1444», for parsing what people type.
    public static func westernDigits(_ text: String) -> String {
        String(text.map { ch in
            if let i = easternDigits.firstIndex(of: ch) { return Character(String(i)) }
            return ch
        })
    }

    /// Removes tashkeel and tatweel and unifies alef, yaa and taa marbuta forms.
    /// For matching only, never for display.
    public static func normalize(_ text: String) -> String {
        var out = ""
        out.reserveCapacity(text.count)
        for scalar in westernDigits(text).unicodeScalars {
            switch scalar.value {
            case 0x064B...0x065F, 0x0670, 0x06D6...0x06ED, 0x0640: continue // marks, tatweel
            case 0x0623, 0x0625, 0x0622, 0x0671: out.append("ا")
            case 0x0649: out.append("ي")
            case 0x0629: out.append("ه")
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: Counting nouns

    /// Arabic counted nouns: one, two, 3–10, 11+.
    public struct Noun: Sendable {
        public var one: String      // «ليلة واحدة»
        public var two: String      // «ليلتان»
        public var few: String      // «ليالٍ»   (3–10)
        public var many: String     // «ليلة»    (11+)

        public static let night = Noun(one: "ليلة واحدة", two: "ليلتان", few: "ليالٍ", many: "ليلة")
        public static let prayer = Noun(one: "صلاة واحدة", two: "صلاتان", few: "صلوات", many: "صلاة")
        public static let recitation = Noun(one: "تلاوة واحدة", two: "تلاوتان", few: "تلاوات", many: "تلاوة")
        public static let year = Noun(one: "عام واحد", two: "عامان", few: "أعوام", many: "عامًا")
        public static let minute = Noun(one: "دقيقة", two: "دقيقتان", few: "دقائق", many: "دقيقة")
        public static let track = Noun(one: "مقطع واحد", two: "مقطعان", few: "مقاطع", many: "مقطعًا")
        public static let surah = Noun(one: "سورة واحدة", two: "سورتان", few: "سور", many: "سورة")
        public static let ayah = Noun(one: "آية واحدة", two: "آيتان", few: "آيات", many: "آية")
        public static let day = Noun(one: "يوم واحد", two: "يومان", few: "أيام", many: "يومًا")
        public static let mushaf = Noun(one: "مصحف واحد", two: "مصحفان", few: "مصاحف", many: "مصحفًا")
    }

    /// 1 → «ليلة واحدة», 2 → «ليلتان», 5 → «٥ ليالٍ», 29 → «٢٩ ليلة».
    public static func count(_ n: Int, _ noun: Noun) -> String {
        switch n {
        case 1: return noun.one
        case 2: return noun.two
        case 3...10: return "\(digits(n)) \(noun.few)"
        default: return "\(digits(n)) \(noun.many)"
        }
    }

    // MARK: Time

    /// 2292 → «٣٨ د», 6540 → «ساعة و٤٩ د».
    public static func shortDuration(seconds: Int) -> String {
        let minutes = max(1, Int((Double(seconds) / 60).rounded()))
        if minutes < 60 { return "\(digits(minutes)) د" }
        let h = minutes / 60, m = minutes % 60
        let hours = h == 1 ? "ساعة" : h == 2 ? "ساعتان" : "\(digits(h)) ساعات"
        return m == 0 ? hours : "\(hours) و\(digits(m)) د"
    }

    /// 1450.4 → «٢٤:١٠», 3725 → «١:٠٢:٠٥».
    public static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds.rounded(.down)))
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        let text = h > 0
            ? String(format: "%d:%02d:%02d", h, m, sec)
            : String(format: "%d:%02d", m, sec)
        return digits(text)
    }

    /// «بقي ١٤ دقيقة».
    public static func remaining(seconds: Int) -> String {
        let minutes = max(1, Int((Double(seconds) / 60).rounded()))
        return "بقي \(count(minutes, .minute))"
    }

    /// Joins names the way the catalog does: «أ»، «أ وب»، «أ، ب وج»، «من أ إلى د».
    public static func list(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2...3: return items.dropLast().joined(separator: "، ") + " و" + items.last!
        default: return "من \(items.first!) إلى \(items.last!)"
        }
    }

    public static let hijriMonths = ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة",
                                     "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"]

    /// Ordinal night names for titles: 7 → «السابعة», 27 → «السابعة والعشرون».
    public static func ordinalFeminine(_ n: Int) -> String {
        let units = ["", "الأولى", "الثانية", "الثالثة", "الرابعة", "الخامسة", "السادسة", "السابعة", "الثامنة", "التاسعة"]
        let unitsCompound = ["", "الحادية", "الثانية", "الثالثة", "الرابعة", "الخامسة", "السادسة", "السابعة", "الثامنة", "التاسعة"]
        switch n {
        case 1...9: return units[n]
        case 10: return "العاشرة"
        case 11...19: return "\(unitsCompound[n - 10]) عشرة"
        case 20: return "العشرون"
        case 21...29: return "\(unitsCompound[n - 20]) والعشرون"
        case 30: return "الثلاثون"
        default: return digits(n)
        }
    }
}
