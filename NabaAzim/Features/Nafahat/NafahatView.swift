import AVFoundation
import NabaKit
import SwiftData
import SwiftUI

/// Plays one «نفحة» at a time while the نفحات screen is open. Separate from the main player
/// so short clips do not replace «أكمل من حيث توقفت» or the lock screen recitation.
@MainActor
@Observable
final class NafhaPlayer {
    private(set) var time: Double = 0
    private(set) var isPlaying = false
    private(set) var current: Nafha?

    @ObservationIgnored private let player = AVPlayer()
    @ObservationIgnored private var observer: Any?
    @ObservationIgnored private var endObserver: NSObjectProtocol?

    init() {
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.05, preferredTimescale: 600), queue: .main) { [weak self] t in
            MainActor.assumeIsolated { self?.time = t.seconds.isFinite ? t.seconds : 0 }
        }
    }

    func play(_ n: Nafha) {
        guard let url = URL(string: n.audioURL) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        current = n
        time = 0
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                // Clips loop, like the website's نفحات.
                self?.player.seek(to: .zero)
                self?.player.play()
            }
        }
        player.play()
        isPlaying = true
    }

    func toggle() {
        if isPlaying { player.pause() } else { player.play() }
        isPlaying.toggle()
    }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        isPlaying = false
        current = nil
    }
}

/// Full-screen clips, one per page: swipe up for the next. The ayah is shown in the Mushaf
/// font with the word being recited lit, التفسير الميسر is one tap away, and «استمع للّيلة كاملة»
/// opens the original recitation at the same moment.
struct NafahatView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var mainPlayer
    @Environment(\.dismiss) private var dismiss
    @State private var clips = NafhaPlayer()
    @State private var position: String?

    var body: some View {
        ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(Array(app.nafahat.enumerated()), id: \.element.id) { i, n in
                    NafhaPage(nafha: n, index: i, total: app.nafahat.count, clips: clips,
                              close: { dismiss() }, listenToFull: { listenToFull(n) })
                    .containerRelativeFrame([.horizontal, .vertical])
                    .id(n.id)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $position)
        .scrollIndicators(.hidden)
        .ignoresSafeArea()
        .background(Color(red: 0.05, green: 0.045, blue: 0.035))
        .environment(\.colorScheme, .dark)
        .onAppear {
            mainPlayer.pause()
            position = position ?? app.nafahat.first?.id
        }
        .onChange(of: position, initial: true) { _, id in
            if let n = app.nafahat.first(where: { $0.id == id }) { clips.play(n) }
        }
        .onDisappear { clips.stop() }
    }

    private func listenToFull(_ n: Nafha) {
        guard let id = n.trackID, let ref = app.index.ref(trackID: id) else { return }
        clips.stop()
        dismiss()
        let start = Int(n.offset + clips.time)
        mainPlayer.play(TrackRef(track: ref.track, collection: ref.collection, startAt: start), resume: false)
    }
}

private struct NafhaPage: View {
    let nafha: Nafha
    let index: Int
    let total: Int
    let clips: NafhaPlayer
    let close: () -> Void
    let listenToFull: () -> Void

    @Environment(\.modelContext) private var context
    @State private var showTafsir = false
    @State private var showCard = false
    @State private var marked = false

    private var isActive: Bool { clips.current?.id == nafha.id }
    private var time: Double { isActive ? clips.time : 0 }
    private var ayahIndex: Int { nafha.ayahIndex(at: time) }

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(red: 0.17, green: 0.13, blue: 0.07), Color(red: 0.05, green: 0.045, blue: 0.035)],
                           center: .init(x: 0.5, y: 0.35), startRadius: 10, endRadius: 520)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("نفحات").font(.ui(.headline))
                        Text("\(ArabicText.digits(index + 1)) من \(ArabicText.digits(total))")
                            .font(.ui(.footnote)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(action: close) {
                        Image(systemName: "xmark").font(.ui(.headline)).frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("إغلاق")
                }
                .padding(.horizontal, 24)
                .padding(.top, 60)

                Spacer()

                ayah
                    .padding(.horizontal, 28)
                    .contentShape(.rect)
                    .onTapGesture { clips.toggle() }

                Text("\(nafha.surah) · \(ArabicText.digits(nafha.ayat[ayahIndex].number))")
                    .font(.ui(.subheadline))
                    .foregroundStyle(.secondary)
                    .padding(.top, 16)

                Button("التفسير الميسر") { showTafsir = true }
                    .font(.ui(.subheadline, .medium))
                    .foregroundStyle(Theme.tint)
                    .frame(minHeight: 44)
                    .padding(.top, 8)

                Spacer()

                bottom
                    .padding(.horizontal, 24)
                    .padding(.bottom, 44)
            }
        }
        .sheet(isPresented: $showCard) {
            ShareCardSheet(title: "\(nafha.surah) \(nafha.range)", subtitle: nafha.source,
                           ayah: nafha.ayat.prefix(2).map(\.text).joined(separator: " "))
                .presentationDetents([.large])
                .environment(\.colorScheme, .light)
        }
        .sheet(isPresented: $showTafsir) {
            TafsirSheet(nafha: nafha, ayahIndex: ayahIndex)
                .presentationDetents([.medium, .large])
        }
    }

    /// The current ayah with past words full, the current word lit, coming words dimmed.
    private var ayah: some View {
        let a = nafha.ayat[ayahIndex]
        let words = a.text.split(separator: " ").map(String.init)
        let current = isActive ? nafha.wordIndex(at: time, inAyah: ayahIndex) : nil
        var text = AttributedString()
        for (i, w) in words.enumerated() {
            var part = AttributedString(w + (i < words.count - 1 ? " " : ""))
            if let c = current {
                part.foregroundColor = i == c ? Theme.tint : (i < c ? .white : .white.opacity(0.45))
            } else {
                part.foregroundColor = .white
            }
            text += part
        }
        return Text(text)
            .font(.quran(32))
            .lineSpacing(14)
            .multilineTextAlignment(.center)
            .animation(.easeOut(duration: 0.15), value: current)
            .accessibilityLabel(a.text)
    }

    private var bottom: some View {
        VStack(spacing: 16) {
            ProgressView(value: min(time, nafha.duration), total: max(nafha.duration, 1))
                .tint(Theme.tint)
                .environment(\.layoutDirection, .leftToRight)
            HStack {
                if nafha.trackID != nil {
                    Button("استمع للّيلة كاملة", action: listenToFull)
                        .foregroundStyle(Theme.tint)
                }
                Spacer()
                Button(marked ? "حُفظت العلامة" : "علامة") {
                    if let id = nafha.trackID {
                        context.insert(Bookmark(trackID: id, time: nafha.offset + time))
                        try? context.save()
                        marked = true
                    }
                }
                .disabled(nafha.trackID == nil)
                Spacer()
                Menu("مشاركة") {
                    Button("بطاقة مصمّمة") { showCard = true }
                    ShareLink("نص الآيات", item: shareText)
                }
            }
            .font(.ui(.subheadline, .medium))
            .buttonStyle(.plain)
            .frame(minHeight: 44)
        }
    }

    private var shareText: String {
        let a = nafha.ayat.map(\.text).joined(separator: " ")
        return "﴿\(a)﴾\n\(nafha.surah) \(nafha.range) — الشيخ ناصر القطامي"
    }
}

private struct TafsirSheet: View {
    let nafha: Nafha
    let ayahIndex: Int

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("التفسير الميسر").font(.ui(.headline)).foregroundStyle(Theme.tint)
                ForEach(Array(nafha.ayat.enumerated()), id: \.offset) { i, a in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(nafha.surah) · \(ArabicText.digits(a.number))")
                            .font(.ui(.subheadline, .semibold))
                            .foregroundStyle(i == ayahIndex ? Theme.tint : .secondary)
                        Text(a.tafsir).font(.ui(.body)).lineSpacing(6)
                    }
                }
                Text("المصدر: التفسير الميسر، مجمع الملك فهد لطباعة المصحف الشريف.")
                    .font(.ui(.caption)).foregroundStyle(.secondary)
            }
            .padding(24)
        }
    }
}
