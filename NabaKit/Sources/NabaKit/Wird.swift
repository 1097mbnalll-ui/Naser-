import Foundation

/// «وردي اليوم»: minutes listened per day against a daily goal, as on the website.
public enum Wird {
    /// «2026-11-30» in the listener's calendar.
    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Consecutive days that reached the goal, ending today (or yesterday if today is not done yet).
    public static func streak(seconds: [String: Double], goalMinutes: Int, today: Date = .now,
                              calendar: Calendar = .current) -> Int {
        let goal = Double(max(1, goalMinutes) * 60)
        var day = today
        if (seconds[dayKey(day, calendar: calendar)] ?? 0) < goal {
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        var n = 0
        while (seconds[dayKey(day, calendar: calendar)] ?? 0) >= goal {
            n += 1
            day = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        }
        return n
    }

    /// «٤٠ دقيقة» or «٣٫٥ ساعة».
    public static func total(_ seconds: Double) -> String {
        if seconds < 3600 { return ArabicText.count(Int((seconds / 60).rounded()), .minute) }
        let h = (seconds / 3600 * 10).rounded() / 10
        let text = h == h.rounded() ? String(Int(h)) : String(format: "%.1f", h).replacingOccurrences(of: ".", with: "٫")
        return ArabicText.digits(text) + " ساعة"
    }
}
