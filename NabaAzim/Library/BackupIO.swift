import Foundation
import SwiftData

extension ModelContext {
    /// Writes the backup to a temporary file and returns it, for sharing or saving to Files.
    func exportBackup(wirdGoal: Int) throws -> URL {
        let favorites = try fetch(FetchDescriptor<FavoriteTrack>()).map(\.trackID)
        let records = try fetch(FetchDescriptor<ListeningRecord>()).map {
            Backup.Record(id: $0.trackID, position: $0.position, duration: $0.duration, updatedAt: $0.updatedAt, playCount: $0.playCount)
        }
        let marks = try fetch(FetchDescriptor<Bookmark>()).map { Backup.Mark(id: $0.trackID, time: $0.time, createdAt: $0.createdAt) }
        let lists = try fetch(FetchDescriptor<Playlist>()).map { Backup.List(name: $0.name, ids: $0.trackIDs, createdAt: $0.createdAt) }
        let days = try fetch(FetchDescriptor<DailyListening>()).map { Backup.Day(day: $0.day, seconds: $0.seconds) }
        let backup = Backup(favorites: favorites, records: records, bookmarks: marks, playlists: lists, days: days, wirdGoal: wirdGoal)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("نبأ-عظيم-نسخة-احتياطية.json")
        try encoder.encode(backup).write(to: url)
        return url
    }

    /// Merges a backup into what is already here; nothing is deleted. Returns the saved daily goal.
    @discardableResult
    func importBackup(from url: URL) throws -> Int {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let b = try decoder.decode(Backup.self, from: Data(contentsOf: url))

        for id in b.favorites where !isFavorite(id) { insert(FavoriteTrack(trackID: id)) }
        for r in b.records {
            if let mine = record(for: r.id) {
                if r.updatedAt > mine.updatedAt { mine.position = r.position; mine.duration = r.duration; mine.updatedAt = r.updatedAt }
                mine.playCount = max(mine.playCount, r.playCount)
            } else {
                let n = ListeningRecord(trackID: r.id, position: r.position, duration: r.duration, updatedAt: r.updatedAt)
                n.playCount = r.playCount
                insert(n)
            }
        }
        let existingMarks = Set(try fetch(FetchDescriptor<Bookmark>()).map { "\($0.trackID)@\(Int($0.time))" })
        for m in b.bookmarks where !existingMarks.contains("\(m.id)@\(Int(m.time))") {
            insert(Bookmark(trackID: m.id, time: m.time, createdAt: m.createdAt))
        }
        let existingLists = Set(try fetch(FetchDescriptor<Playlist>()).map(\.name))
        for l in b.playlists where !existingLists.contains(l.name) {
            insert(Playlist(name: l.name, trackIDs: l.ids, createdAt: l.createdAt))
        }
        for d in b.days {
            let day = d.day
            let desc = FetchDescriptor<DailyListening>(predicate: #Predicate { $0.day == day })
            if let mine = try fetch(desc).first { mine.seconds = max(mine.seconds, d.seconds) } else { insert(DailyListening(day: d.day, seconds: d.seconds)) }
        }
        try save()
        return b.wirdGoal
    }
}
