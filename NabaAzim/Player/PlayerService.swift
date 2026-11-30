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
    var rate: Float = 1 {
        didSet {
            if isYouTube { youtube.setRate(rate); updateNowPlaying(); return }
            player.defaultRate = rate; if isPlaying { player.rate = rate }; updateNowPlaying()
        }
    }
    var repeatsTrack = false
    private(set) var sleepTimer: SleepTimer?
    private(set) var failed = false
    /// Showing the recorded video instead of audio only (when the recitation has one).
    private(set) var showsVideo = false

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
    @ObservationIgnored private var lastTick: Double?
    @ObservationIgnored private var pendingListen: Double = 0
    @ObservationIgnored private var fadeTask: Task<Void, Never>?

    /// The underlying player, for the video view (AVKit draws the picture and picture-in-picture).
    var engine: AVPlayer { player }

    /// YouTube-only recitations play in YouTube's embedded player instead of AVPlayer.
    @ObservationIgnored let youtube: YouTubePlayer
    var isYouTube: Bool { current?.track.isYouTube == true }

    /// The video address of the current recitation, if it was filmed.
    var videoURL: URL? {
        guard let t = current?.track else { return nil }
        if let v = t.videoURL { return URL(string: v) }
        return t.isVideo == true ? t.streamURL : nil
    }

    init() {
        youtube = YouTubePlayer()
        player.automaticallyWaitsToMinimizeStalling = true
        artwork = UIImage(named: "Portrait").map(Self.makeArtwork)
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600),
                                                      queue: .main) { [weak self] t in
            MainActor.assumeIsolated { self?.tick(t.seconds) }
        }
        observeSession()
        configureRemoteCommands()
        youtube.onTime = { [weak self] t, d in self?.youTubeTick(t, d) }
        youtube.onState = { [weak self] s in self?.youTubeState(s) }
        youtube.onError = { [weak self] _ in
            guard let self else { return }
            self.failed = true
            self.isPlaying = false
            self.updateNowPlaying()
        }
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

        if let id = ref.track.youtubeID {
            playYouTube(ref, id: id, queue: queue, resume: resume)
            return
        }
        if isYouTube { youtube.stop() }

        let url = downloads?.localURL(for: ref.track.id) ?? ref.track.streamURL
        guard let url else { return }
        current = ref
        showsVideo = false
        lastTick = nil
        context?.countPlay(trackID: ref.track.id)
        self.queue = queue.isEmpty ? [ref] : queue
        failed = false
        duration = Double(ref.track.duration)
        time = Double(ref.startAt)
        chapterIndex = ref.track.chapterIndex(at: time)
        if sleepTimer == .endOfChapter { sleepChapter = chapterIndex }

        let item = AVPlayerItem(asset: Self.audioAsset(url, for: ref.track))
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
        fadeIn()
        updateNowPlaying()
        prefetchNext()
    }

    /// GitHub serves release files as application/octet-stream, and downloads are saved with an
    /// `.audio` extension, so AVFoundation is told up front that an m4a recitation is MPEG-4 audio.
    static func audioAsset(_ url: URL, for track: Track) -> AVURLAsset {
        guard track.url.lowercased().hasSuffix(".m4a") else { return AVURLAsset(url: url) }
        return AVURLAsset(url: url, options: [AVURLAssetOutOfBandMIMETypeKey: "audio/mp4"])
    }

    /// A YouTube-only recitation: AVPlayer stops and YouTube's player takes over.
    private func playYouTube(_ ref: TrackRef, id: String, queue: [TrackRef], resume: Bool) {
        fadeTask?.cancel()
        player.pause()
        player.replaceCurrentItem(with: nil)
        current = ref
        showsVideo = false
        lastTick = nil
        context?.countPlay(trackID: ref.track.id)
        self.queue = queue.isEmpty ? [ref] : queue
        failed = false
        duration = Double(ref.track.duration)
        var start = Double(ref.startAt)
        if resume, ref.startAt == 0, let rec = context?.record(for: ref.track.id), !rec.isFinished, rec.position > 10 {
            start = rec.position
        }
        time = start
        chapterIndex = ref.track.chapterIndex(at: time)
        if sleepTimer == .endOfChapter { sleepChapter = chapterIndex }
        youtube.load(id: id, start: start, autoplay: true)
        youtube.setRate(rate)
        isPlaying = true
        isBuffering = true
        updateNowPlaying()
    }

    private func youTubeTick(_ seconds: Double, _ total: Double) {
        guard isYouTube, seconds.isFinite else { return }
        if isPlaying, !isBuffering, let last = lastTick {
            let delta = seconds - last
            if delta > 0, delta < 2 { pendingListen += delta / Double(max(rate, 0.5)) }
        }
        lastTick = seconds
        if pendingListen >= 15 { flushListening() }
        time = seconds
        if total.isFinite, total > 0 { duration = total }
        let newChapter = current?.track.chapterIndex(at: seconds)
        if newChapter != chapterIndex {
            chapterIndex = newChapter
            updateNowPlaying()
        }
        checkSleepTimer()
        saveProgress()
    }

    private func youTubeState(_ state: Int) {
        guard isYouTube else { return }
        switch state {
        case 0: isBuffering = false; trackEnded()
        case 1: isPlaying = true; isBuffering = false; failed = false
        case 2: isPlaying = false; isBuffering = false; saveProgress(force: true)
        case 3: isBuffering = true
        default: break
        }
        updateNowPlaying()
    }

    /// «بداية هادئة»: the sound rises over a second and a half instead of starting at full volume.
    private func fadeIn() {
        fadeTask?.cancel()
        guard UserDefaults.standard.object(forKey: "softStart") as? Bool ?? true else { player.volume = 1; return }
        player.volume = 0
        fadeTask = Task { @MainActor [weak self] in
            for step in 1...15 {
                try? await Task.sleep(for: .milliseconds(100))
                guard let self, !Task.isCancelled else { return }
                self.player.volume = Float(step) / 15
            }
        }
    }

    /// Opens the connection to the next recitation early, so it starts without waiting.
    private func prefetchNext() {
        guard let cur = current, let pos = queue.firstIndex(of: cur), pos + 1 < queue.count,
              !queue[pos + 1].track.isYouTube,
              downloads?.localURL(for: queue[pos + 1].track.id) == nil,
              let url = queue[pos + 1].track.streamURL else { return }
        let asset = Self.audioAsset(url, for: queue[pos + 1].track)
        Task.detached(priority: .utility) { _ = try? await asset.load(.isPlayable) }
    }

    /// Switches between audio and the filmed video at the same moment.
    func setVideo(_ on: Bool) {
        guard on != showsVideo, let ref = current else { return }
        let target: URL? = on ? videoURL : (downloads?.localURL(for: ref.track.id) ?? ref.track.streamURL)
        guard let target else { return }
        let at = time, wasPlaying = isPlaying
        let item = on ? AVPlayerItem(url: target) : AVPlayerItem(asset: Self.audioAsset(target, for: ref.track))
        player.replaceCurrentItem(with: item)
        observe(item)
        player.seek(to: CMTime(seconds: at, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        if wasPlaying { player.playImmediately(atRate: rate) }
        showsVideo = on
    }

    func togglePlay() { isPlaying ? pause() : resumePlayback() }

    func resumePlayback() {
        guard current != nil else { return }
        configureSession()
        if isYouTube {
            youtube.play()
            isPlaying = true
            updateNowPlaying()
            return
        }
        player.playImmediately(atRate: rate)
        isPlaying = true
        fadeIn()
        updateNowPlaying()
    }

    func pause() {
        if isYouTube { youtube.pause() } else { player.pause() }
        isPlaying = false
        saveProgress(force: true)
        updateNowPlaying()
    }

    func seek(to seconds: Double) {
        let t = min(max(0, seconds), max(0, duration - 1))
        time = t
        chapterIndex = current?.track.chapterIndex(at: t)
        lastTick = nil
        if isYouTube {
            youtube.seek(to: t)
        } else {
            player.seek(to: CMTime(seconds: t, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        }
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
        // While YouTube plays, AVPlayer is idle and its clock must not overwrite YouTube's.
        guard current != nil, !isYouTube, seconds.isFinite else { return }
        // «وردي اليوم»: count only time actually heard (not seeks), and only while playing.
        if isPlaying, player.timeControlStatus == .playing, let last = lastTick {
            let delta = seconds - last
            // Wall-clock time, whatever the speed.
            if delta > 0, delta < 2 { pendingListen += delta / Double(max(rate, 0.5)) }
        }
        lastTick = seconds
        if pendingListen >= 15 { flushListening() }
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

    private func flushListening() {
        guard pendingListen > 0, let context else { return }
        context.addListening(seconds: pendingListen, on: Wird.dayKey(.now))
        pendingListen = 0
    }

    private func saveProgress(force: Bool = false) {
        guard let ref = current, let context, duration > 0 else { return }
        guard force || Date().timeIntervalSince(lastSaved) > 5 else { return }
        if force { flushListening() }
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
