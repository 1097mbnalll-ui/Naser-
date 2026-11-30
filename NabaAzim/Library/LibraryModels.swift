import Foundation
import SwiftData

/// Where the listener stopped in a recitation. Also the source of «استمعت مؤخرًا».
@Model
final class ListeningRecord {
    @Attribute(.unique) var trackID: String
    var position: Double
    var duration: Double
    var updatedAt: Date
    /// How many times it was started: «الأكثر استماعًا لديك».
    var playCount: Int = 0

    init(trackID: String, position: Double, duration: Double, updatedAt: Date = .now) {
        self.trackID = trackID
        self.position = position
        self.duration = duration
        self.updatedAt = updatedAt
    }

    /// Finished when less than half a minute is left.
    var isFinished: Bool { duration > 0 && position >= duration - 30 }
    var remaining: Double { max(0, duration - position) }
    var progress: Double { duration > 0 ? min(1, position / duration) : 0 }
}

@Model
final class FavoriteTrack {
    @Attribute(.unique) var trackID: String
    var addedAt: Date

    init(trackID: String, addedAt: Date = .now) {
        self.trackID = trackID
        self.addedAt = addedAt
    }
}

/// Seconds listened on one day, for «وردي اليوم».
@Model
final class DailyListening {
    @Attribute(.unique) var day: String
    var seconds: Double

    init(day: String, seconds: Double = 0) {
        self.day = day
        self.seconds = seconds
    }
}

/// «قوائمي»: a list the listener made, in their order.
@Model
final class Playlist {
    var id: UUID
    var name: String
    var trackIDs: [String]
    var createdAt: Date

    init(name: String, trackIDs: [String] = [], createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.trackIDs = trackIDs
        self.createdAt = createdAt
    }
}

/// «علامة»: a moment inside a recitation the listener wants to come back to.
@Model
final class Bookmark {
    var trackID: String
    var time: Double
    var createdAt: Date

    init(trackID: String, time: Double, createdAt: Date = .now) {
        self.trackID = trackID
        self.time = time
        self.createdAt = createdAt
    }
}

extension ModelContext {
    func isFavorite(_ trackID: String) -> Bool {
        let d = FetchDescriptor<FavoriteTrack>(predicate: #Predicate { $0.trackID == trackID })
        return ((try? fetchCount(d)) ?? 0) > 0
    }

    func toggleFavorite(_ trackID: String) {
        let d = FetchDescriptor<FavoriteTrack>(predicate: #Predicate { $0.trackID == trackID })
        if let existing = try? fetch(d).first {
            delete(existing)
        } else {
            insert(FavoriteTrack(trackID: trackID))
        }
        try? save()
    }

    func record(for trackID: String) -> ListeningRecord? {
        let d = FetchDescriptor<ListeningRecord>(predicate: #Predicate { $0.trackID == trackID })
        return try? fetch(d).first
    }

    func countPlay(trackID: String) {
        if let r = record(for: trackID) {
            r.playCount += 1
        } else {
            let r = ListeningRecord(trackID: trackID, position: 0, duration: 0)
            r.playCount = 1
            insert(r)
        }
        try? save()
    }

    func addListening(seconds: Double, on day: String) {
        let d = FetchDescriptor<DailyListening>(predicate: #Predicate { $0.day == day })
        if let existing = try? fetch(d).first {
            existing.seconds += seconds
        } else {
            insert(DailyListening(day: day, seconds: seconds))
        }
        try? save()
    }

    func saveProgress(trackID: String, position: Double, duration: Double) {
        if let r = record(for: trackID) {
            r.position = position
            r.duration = duration
            r.updatedAt = .now
        } else {
            insert(ListeningRecord(trackID: trackID, position: position, duration: duration))
        }
        try? save()
    }
}
