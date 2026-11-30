import Foundation
import NabaKit
import Observation

/// Saves recitations for listening without internet.
///
/// Uses a background URLSession so a long download keeps going when the app is closed.
/// Files live in Application Support/Downloads (not Caches, so iOS does not purge them)
/// and are excluded from iCloud backup because they can always be downloaded again.
@MainActor
@Observable
final class DownloadManager {
    static let sessionID = "nabaazim.downloads"

    private(set) var downloaded: Set<String> = []
    /// trackID → 0…1 while downloading.
    private(set) var progress: [String: Double] = [:]
    private(set) var totalBytes: Int64 = 0

    @ObservationIgnored private var session: URLSession!
    @ObservationIgnored private let delegate = DownloadDelegate()
    @ObservationIgnored var backgroundCompletion: (() -> Void)?

    let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var url = base.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }()

    init() {
        let config = URLSessionConfiguration.background(withIdentifier: Self.sessionID)
        config.sessionSendsLaunchEvents = true
        config.isDiscretionary = false
        delegate.manager = self
        session = URLSession(configuration: config, delegate: delegate, delegateQueue: nil)
        scan()
    }

    func localURL(for trackID: String) -> URL? {
        downloaded.contains(trackID) ? file(for: trackID) : nil
    }

    func isDownloading(_ trackID: String) -> Bool { progress[trackID] != nil }

    func download(_ track: Track, allowCellular: Bool) {
        guard !track.isYouTube, !downloaded.contains(track.id), progress[track.id] == nil, let url = track.streamURL else { return }
        var request = URLRequest(url: url)
        request.allowsCellularAccess = allowCellular
        let task = session.downloadTask(with: request)
        task.taskDescription = track.id
        progress[track.id] = 0
        task.resume()
    }

    func cancel(_ trackID: String) {
        session.getAllTasks { tasks in
            tasks.filter { $0.taskDescription == trackID }.forEach { $0.cancel() }
        }
        progress[trackID] = nil
    }

    func remove(_ trackID: String) {
        try? FileManager.default.removeItem(at: file(for: trackID))
        scan()
    }

    func removeAll() {
        for id in downloaded { try? FileManager.default.removeItem(at: file(for: id)) }
        scan()
    }

    // MARK: Called by the delegate

    fileprivate func file(for trackID: String) -> URL {
        folder.appendingPathComponent(trackID + ".audio")
    }

    fileprivate func didProgress(_ trackID: String, _ value: Double) {
        if progress[trackID] != nil { progress[trackID] = value }
    }

    fileprivate func didFinish(_ trackID: String) {
        progress[trackID] = nil
        scan()
    }

    fileprivate func didFail(_ trackID: String) {
        progress[trackID] = nil
    }

    fileprivate func finishBackgroundEvents() {
        backgroundCompletion?()
        backgroundCompletion = nil
    }

    private func scan() {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        var ids = Set<String>(), bytes: Int64 = 0
        for f in files where f.pathExtension == "audio" {
            ids.insert(f.deletingPathExtension().lastPathComponent)
            bytes += Int64((try? f.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        downloaded = ids
        totalBytes = bytes
    }
}

/// URLSession calls back on its own queue. This object moves the file synchronously
/// (the temporary file is deleted as soon as the callback returns), then hops to the main actor.
private final class DownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    weak var manager: DownloadManager?

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let id = downloadTask.taskDescription,
              let http = downloadTask.response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
        else { return }
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Downloads", isDirectory: true)
        let target = folder.appendingPathComponent(id + ".audio")
        try? FileManager.default.removeItem(at: target)
        try? FileManager.default.moveItem(at: location, to: target)
        let m = manager
        Task { @MainActor in m?.didFinish(id) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard let id = downloadTask.taskDescription, totalBytesExpectedToWrite > 0 else { return }
        let value = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        let m = manager
        Task { @MainActor in m?.didProgress(id, value) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard error != nil, let id = task.taskDescription else { return }
        let m = manager
        Task { @MainActor in m?.didFail(id) }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        let m = manager
        Task { @MainActor in m?.finishBackgroundEvents() }
    }
}
