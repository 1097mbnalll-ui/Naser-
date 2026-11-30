import NabaKit
import SwiftUI

/// The tab bar's bottom accessory. The system draws the glass around it;
/// we only lay out the content, with a compact version when the tab bar is minimized.
struct MiniPlayerView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        if let ref = player.current {
            HStack(spacing: 12) {
                Image("Portrait")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 32, height: 32, alignment: .top)
                    .clipShape(.circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title(ref)).font(.subheadline.weight(.semibold)).lineLimit(1)
                    if placement != .inline, let sub = subtitle(ref) {
                        Text(sub).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                Button {
                    // A YouTube recitation resumes on «يُشغَّل الآن», where its player is visible.
                    if player.isYouTube, !player.isPlaying { app.isShowingNowPlaying = true }
                    player.togglePlay()
                } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isPlaying ? "إيقاف مؤقت" : "تشغيل")
            }
            .padding(.horizontal, 12)
            .contentShape(.rect)
            .onTapGesture { app.isShowingNowPlaying = true }
            .accessibilityAction(named: "فتح شاشة التشغيل") { app.isShowingNowPlaying = true }
        }
    }

    private func title(_ ref: TrackRef) -> String {
        [ref.track.title, ref.year.map { ArabicText.digits($0) + "هـ" }].compactMap { $0 }.joined(separator: " · ")
    }

    private func subtitle(_ ref: TrackRef) -> String? {
        let chapter = player.currentChapter.map { "سورة \($0.title)" }
        let left = player.duration > 0 ? ArabicText.remaining(seconds: Int(player.remaining)) : nil
        let parts = [chapter, left].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
