import NabaKit
import SwiftUI

/// The player above the tab bar. As Apple's bottom accessory (`compact`) the system draws the
/// Liquid Glass around it and we lay out only the content, in the site's colours and type:
/// a gold seal with the year, the recitation in Amiri, and the gold play button.
/// Outside the accessory it is the site's night-brown player card.
struct MiniPlayerView: View {
    var compact = false

    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        if let ref = player.current {
            if compact { accessory(ref) } else { card(ref) }
        }
    }

    // MARK: Accessory (inside Apple's glass)

    private func accessory(_ ref: TrackRef) -> some View {
        HStack(spacing: 10) {
            ZStack {
                EightPointSeal(fill: Color.clear, stroke: Theme.lineStrong, lineWidth: 1.2, cornerRadius: 3)
                Text(ref.year.map { ArabicText.digits($0 % 100) } ?? "")
                    .font(.ui(.caption2, .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 0) {
                Text(title(ref))
                    .font(.display(16, relativeTo: .subheadline))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                if placement != .inline, let sub = subtitle(ref) {
                    Text(sub).font(.ui(.caption2)).foregroundStyle(Theme.muted).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            playButton(size: 36, symbolSize: 14)
        }
        .padding(.horizontal, 10)
        .contentShape(.rect)
        .onTapGesture { app.isShowingNowPlaying = true }
        .accessibilityAction(named: "فتح شاشة التشغيل") { app.isShowingNowPlaying = true }
    }

    // MARK: Card (the site's player)

    private func card(_ ref: TrackRef) -> some View {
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
                playButton(size: 48, symbolSize: 19)
            }
        }
        .padding(12)
        .background(Theme.rgb(0x2B1F0E, 0.97), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.rgb(0x8F6A22), lineWidth: 1))
        .contentShape(.rect)
        .onTapGesture { app.isShowingNowPlaying = true }
    }

    private func playButton(size: CGFloat, symbolSize: CGFloat) -> some View {
        Button {
            // A YouTube recitation resumes on «يُشغَّل الآن», where its player is visible.
            if player.isYouTube, !player.isPlaying { app.isShowingNowPlaying = true }
            player.togglePlay()
        } label: {
            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: symbolSize, weight: .bold))
                .foregroundStyle(Theme.rgb(0x2B1F0E))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size, height: size)
                .background(Theme.brightGold, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(player.isPlaying ? "إيقاف مؤقت" : "تشغيل")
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
