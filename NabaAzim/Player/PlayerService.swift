import AVFoundation
import MediaPlayer
import NabaKit
import Observation
import SwiftData
import UIKit

/// Plays recitations: streaming or downloaded, in the background, with lock screen,
/// headphones and car controls. Next/previous move between surahs inside a recitation
/// (its chapters), then to the next recitation in the queue.
@MainActor
@Observable
final class PlayerService {
    enum SleepTimer: Equatable {
        case endOfChapter
        case endOfTrack
        case at(Date)

        var label: String {
            switch self {
            case .endOfChapter: "نهاية السورة"
            case .endOfTrack: "نهاية التلاوة"
            case .at(let d):
                "بعد \(ArabicText.count(max(1, Int(d.timeIntervalSinceNow / 60)), .minute))"
            }
        }
    }

    private(set) var current: TrackRef?
    private(set) var isPlaying = false
    private(set) var isBuffering = false
    private(set) var time: Double = 0
    private(set) var duration: Double = 0
    private(set) var chapterIndex: Int?
    private(set) var queue: [TrackRef] = []
    var rate: Float = 1 { didSet { player.defaultRate = rate; if isPlaying { player.rate = rate }; updateNowPlaying() } }
    var repeatsTrack = false
    private(set) var sleepTimer: SleepTimer?
    private(set) var failed = false

    static let rates: [Float] = [0.75, 1, 1.25, 1.5]

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private weak var context: ModelContext?
    @ObservationIgnored private weak var downloads: DownloadManager?
    @ObservationIgnored private var lastSaved: Date = .distantPast
    @ObservationIgnored private var sleepChapter: Int?
    @ObservationIgnored private var sessionConfigured = false
    @ObservationIgnored private var artwork: MPMediaItemArtwork?

    init() {
        player.automaticallyWaitsToMinimizeStalling = true
        artwork = UIImage(named: "Portrait").map(Self.makeArtwork)
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
                                                      queue: .main) { [weak self] t in
            MainActor.assumeIsolated { self?.tick(t.seconds) }
        }
        observeSession()
        configureRemoteCommands()
    }

    func attach(context: ModelContext, downloads: DownloadManager) {
        self.context = context
        self.downloads = downloads
    }

    var chapters: [Chapter] { current?.track.chapters ?? [] }
    var currentChapter: Chapter? { chapterIndex.map { chapters[$0] } }
    var remaining: Double { max(0, duration - time) }

    // MARK: Playing

    /// Plays a recitation. Resumes where the listener stopped unless `startAt` says otherwise.
    func play(_ ref: TrackRef, queue: [TrackRef] = [], resume: Bool = true) {
        configureSession()
        saveProgress(force: true)

        let url = downloads?.localURL(for: ref.track.id) ?? ref.track.streamURL
        guard let url else { return }
        current = ref
        self.queue = queue.isEmpty ? [ref] : queue
        failed = false
        duration = Double(ref.track.duration)
        time = Double(ref.startAt)
        chapterIndex = ref.track.chapterIndex(at: time)
        if sleepTimer == .endOfChapter { sleepChapter = chapterIndex }

        let item = AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = 30
        player.replaceCurrentItem(with: item)
        observe(item)

        var start = Double(ref.startAt)
        if resume, ref.startAt == 0, let rec = context?.record(for: ref.track.id), !rec.isFinished, rec.position > 10 {
            start = rec.position
        }
        if start > 0 { player.seek(to: CMTime(seconds: start, preferredTimescale: 600)) }
        time = start
        player.defaultRate = rate
        player.playImmediately(atRate: rate)
        isPlaying = true
        updateNowPlaying()
    }

    func togglePlay() { isPlaying ? pause() : resumePlayback() }

    func resumePlayback() {
        guard current != nil else { return }
        configureSession()
        player.playImmediately(atRate: rate)
        isPlaying = true
        updateNowPlaying()
    }

    func pause() {
        player.pause()
        isPlaying = false
        saveProgress(force: true)
        updateNowPlaying()
    }

    func seek(to seconds: Double) {
        let t = min(max(0, seconds), max(0, duration - 1))
        time = t
        chapterIndex = current?.track.chapterIndex(at: t)
        player.seek(to: CMTime(seconds: t, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        updateNowPlaying()
    }

    func skip(by seconds: Double) { seek(to: time + seconds) }

    func jump(toChapter i: Int) {
        guard chapters.indices.contains(i) else { return }
        seek(to: Double(chapters[i].start))
        if !isPlaying { resumePlayback() }
    }

    /// Next surah inside the recitation, otherwise the next recitation.
    func next() {
        if let i = chapterIndex, i + 1 < chapters.count { jump(toChapter: i + 1); return }
        guard let cur = current, let pos = queue.firstIndex(of: cur), pos + 1 < queue.count else { return }
        play(queue[pos + 1], queue: queue, resume: false)
    }

    /// Back to the start of this surah; if already near it, the previous surah or recitation.
    func previous() {
        if let i = chapterIndex, !chapters.isEmpty {
            let start = Double(chapters[i].start)
            if time - start > 5 { seek(to: start); return }
            if i > 0 { jump(toChapter: i - 1); return }
        } else if time > 5 {
            seek(to: 0); return
        }
        guard let cur = current, let pos = queue.firstIndex(of: cur), pos > 0 else { seek(to: 0); return }
        play(queue[pos - 1], queue: queue, resume: false)
    }

    func playNext(_ ref: TrackRef) {
        guard let cur = current, let pos = queue.firstIndex(of: cur) else { play(ref); return }
        queue.removeAll { $0 == ref }
        queue.insert(ref, at: min(pos + 1, queue.count))
    }

    // MARK: Sleep timer

    func setSleepTimer(_ timer: SleepTimer?) {
        sleepTimer = timer
        sleepChapter = timer == .endOfChapter ? chapterIndex : nil
        player.volume = 1
    }

    func setSleepTimer(minutes: Int) { setSleepTimer(.at(Date().addingTimeInterval(Double(minutes) * 60))) }

    private func checkSleepTimer() {
        guard let timer = sleepTimer, isPlaying else { return }
        switch timer {
        case .endOfChapter:
            if chapters.isEmpty { return } // handled at the end of the track
            if chapterIndex != sleepChapter { sleepNow(); seek(to: Double(chapters[chapterIndex ?? 0].start)) }
        case .endOfTrack:
            break // handled at the end of the track
        case .at(let deadline):
            let left = deadline.timeIntervalSinceNow
            if left <= 0 { sleepNow() } else if left < 10 { player.volume = Float(left / 10) } // gentle fade
        }
    }

    private func sleepNow() {
        pause()
        player.volume = 1
        sleepTimer = nil
        sleepChapter = nil
    }

    // MARK: Ticks and the end of a track

    private func tick(_ seconds: Double) {
        guard current != nil, seconds.isFinite else { return }
        time = seconds
        if let d = player.currentItem?.duration.seconds, d.isFinite, d > 0 { duration = d }
        let newChapter = current?.track.chapterIndex(at: seconds)
        if newChapter != chapterIndex {
            chapterIndex = newChapter
            updateNowPlaying()
        }
        isBuffering = player.timeControlStatus == .waitingToPlayAtSpecifiedRate
        if player.currentItem?.status == .failed, !failed {
            failed = true
            isPlaying = false
        }
        checkSleepTimer()
        saveProgress()
    }

    private func observe(_ item: AVPlayerItem) {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification,
                                                             object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.trackEnded() }
        }
    }

    private func trackEnded() {
        saveProgress(force: true)
        if repeatsTrack { seek(to: 0); resumePlayback(); return }
        if sleepTimer == .endOfTrack || sleepTimer == .endOfChapter { sleepNow(); return }
        if let cur = current, let pos = queue.firstIndex(of: cur), pos + 1 < queue.count {
            play(queue[pos + 1], queue: queue, resume: false)
        } else {
            isPlaying = false
            updateNowPlaying()
        }
    }

    private func saveProgress(force: Bool = false) {
        guard let ref = current, let context, duration > 0 else { return }
        guard force || Date().timeIntervalSince(lastSaved) > 5 else { return }
        lastSaved = Date()
        context.saveProgress(trackID: ref.track.id, position: time, duration: duration)
    }

    // MARK: Audio session

    private func configureSession() {
        guard !sessionConfigured else { return }
        let s = AVAudioSession.sharedInstance()
        // Spoken audio: other apps pause us instead of ducking, and navigation prompts pause us briefly.
        try? s.setCategory(.playback, mode: .spokenAudio, policy: .longFormAudio)
        try? s.setActive(true)
        sessionConfigured = true
    }

    private func observeSession() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let opts = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt).map(AVAudioSession.InterruptionOptions.init)
            MainActor.assumeIsolated {
                guard let self else { return }
                if type == .began {
                    self.isPlaying = false
                    self.saveProgress(force: true)
                } else if type == .ended, opts?.contains(.shouldResume) == true, self.current != nil {
                    self.resumePlayback()
                }
                self.updateNowPlaying()
            }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            MainActor.assumeIsolated {
                // Headphones unplugged: Apple says people expect playback to pause immediately.
                if reason == .oldDeviceUnavailable { self?.pause() }
            }
        }
    }

    // MARK: Lock screen, headphones, car

    private func configureRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.resumePlayback() }; return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.pause() }; return .success
        }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.togglePlay() }; return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.next() }; return .success
        }
        c.previousTrackCommand.addTarget { [weak self] _ in
            MainActor.assumeIsolated { self?.previous() }; return .success
        }
        c.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let e = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let t = e.positionTime
            MainActor.assumeIsolated { self?.seek(to: t) }
            return .success
        }
        c.changePlaybackRateCommand.supportedPlaybackRates = Self.rates.map { NSNumber(value: $0) }
        c.changePlaybackRateCommand.addTarget { [weak self] event in
            guard let e = event as? MPChangePlaybackRateCommandEvent else { return .commandFailed }
            let r = e.playbackRate
            MainActor.assumeIsolated { self?.rate = r }
            return .success
        }
        c.skipForwardCommand.isEnabled = false
        c.skipBackwardCommand.isEnabled = false
    }

    private func updateNowPlaying() {
        guard let ref = current else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: [ref.track.title, currentChapter.map { "سورة " + $0.title }]
                .compactMap { $0 }.joined(separator: " · "),
            MPMediaItemPropertyArtist: "الشيخ ناصر القطامي",
            MPMediaItemPropertyAlbumTitle: ref.collection.title,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: time,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
        ]
        if let artwork { info[MPMediaItemPropertyArtwork] = artwork }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
    }

    /// Built outside the main actor: MediaPlayer calls the image handler on a background queue,
    /// and a main-actor closure there would trap under Swift 6.
    nonisolated private static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }
}
