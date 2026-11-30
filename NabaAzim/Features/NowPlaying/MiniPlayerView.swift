import NabaKit
import SwiftUI

/// The site's player card: night brown, a gold line on top, the recitation in Amiri,
/// a gold seal for the year and the bright gold play button.
struct MiniPlayerView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player

    var body: some View {
        if let ref = player.current {
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    ZStack {
                        EightPointSeal(fill: Color.clear, stroke: Theme.rgb(0xB8913A), lineWidth: 1.3, cornerRadius: 3)
                        Text(ref.year.map { ArabicText.digits($0 % 100) } ?? "")
                            .font(.ui(.caption, .semibold))
                            .foregroundStyle(Theme.rgb(0xE3C36A))
                    }
                    .frame(width: 42, height: 42)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(title(ref))
                            .font(.display(17, relativeTo: .headline))
                            .foregroundStyle(Theme.nightInk)
                            .lineLimit(1)
                        if let sub = subtitle(ref) {
                            Text(sub).font(.ui(.caption)).foregroundStyle(Theme.nightMuted).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 4)
                    HStack(spacing: 2) {
                        Button { player.skip(by: -15) } label: {
                            Image(systemName: "gobackward.15").font(.system(size: 17)).frame(width: 36, height: 44)
                        }
                        .accessibilityLabel("رجوع ١٥ ثانية")
                        Button {
                            // A YouTube recitation resumes on «يُشغَّل الآن», where its player is visible.
                            if player.isYouTube, !player.isPlaying { app.isShowingNowPlaying = true }
                            player.togglePlay()
                        } label: {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(Theme.night)
                                .contentTransition(.symbolEffect(.replace))
                                .frame(width: 48, height: 48)
                                .background(Theme.brightGold, in: .circle)
                                .overlay(Circle().strokeBorder(Theme.rgb(0xF0D78C, 0.12), lineWidth: 4).padding(-4))
                                .shadow(color: .black.opacity(0.35), radius: 8, y: 6)
                        }
                        .accessibilityLabel(player.isPlaying ? "إيقاف مؤقت" : "تشغيل")
                        Button { player.skip(by: 15) } label: {
                            Image(systemName: "goforward.15").font(.system(size: 17)).frame(width: 36, height: 44)
                        }
                        .accessibilityLabel("تقديم ١٥ ثانية")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.nightMuted)
                    .environment(\.layoutDirection, .leftToRight)
                }
                progress
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(Theme.night.opacity(0.97), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .top) {
                Theme.gold.frame(height: 2).clipShape(.capsule).padding(.horizontal, 20)
            }
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.rgb(0x8F6A22), lineWidth: 1))
            .shadow(color: Theme.rgb(0x1E1406, 0.6), radius: 14, y: 14)
            .contentShape(.rect)
            .onTapGesture { app.isShowingNowPlaying = true }
            .accessibilityAction(named: "فتح شاشة التشغيل") { app.isShowingNowPlaying = true }
        }
    }

    /// The thin seek line: gold over a pale track. Media progress does not mirror.
    private var progress: some View {
        GeometryReader { geo in
            let f = player.duration > 0 ? min(1, max(0, player.time / player.duration)) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.rgb(0xF5E2AC, 0.18))
                Capsule().fill(Theme.rgb(0xD9B45E)).frame(width: geo.size.width * f)
            }
        }
        .frame(height: 3)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func title(_ ref: TrackRef) -> String {
        [ref.track.night.map { "الليلة \(ArabicText.digits($0))" } ?? ref.track.title,
         ref.year.map { ArabicText.digits($0) + "هـ" }].compactMap { $0 }.joined(separator: " · ")
    }

    private func subtitle(_ ref: TrackRef) -> String? {
        let chapter = player.currentChapter.map { "سورة \($0.title)" }
        let left = player.duration > 0 ? ArabicText.remaining(seconds: Int(player.remaining)) : nil
        let parts = [chapter, left].compactMap { $0 }
        return parts.isEmpty ? ref.collection.title : parts.joined(separator: " · ")
    }
}
