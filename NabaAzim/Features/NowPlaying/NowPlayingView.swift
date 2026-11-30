import NabaKit
import SwiftData
import SwiftUI

/// «يُشغَّل الآن». Everything the listener may want is visible, written as words;
/// only the three transport controls are icons, because everyone knows them.
struct NowPlayingView: View {
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("allowCellularDownloads") private var allowCellular = true
    @State private var scrubbing: Double?
    @State private var marked = false
    @State private var showCard = false
    /// YouTube recitations: «مرئي» shows the video large, «صوتي» keeps it small beside the portrait.
    /// YouTube requires its player to stay on screen while it plays, so it is never hidden.
    @AppStorage("youTubeCompact") private var youTubeCompact = false

    var body: some View {
        if let ref = player.current {
            ScrollView {
                VStack(spacing: 22) {
                    if player.isYouTube {
                        youTube(ref)
                    } else if player.videoURL != nil {
                        PillPicker(selection: Binding(get: { player.showsVideo }, set: { player.setVideo($0) }),
                                   options: [false, true]) { $0 ? "مرئي" : "صوت" }
                    }
                    if player.isYouTube {
                        EmptyView()
                    } else if player.showsVideo {
                        VideoSurface(player: player.engine)
                            .aspectRatio(16 / 9, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    } else {
                        cover(ref)
                    }
                    titles(ref)
                    if !player.chapters.isEmpty { chapters }
                    scrubber
                    transport
                    if player.failed {
                        Text("تعذّر تشغيل التلاوة. تأكد من الاتصال، أو جرّب نسخة منزّلة.")
                            .font(.ui(.footnote)).foregroundStyle(.red).multilineTextAlignment(.center)
                    }
                    options
                    actions(ref)
                }
                .padding(.horizontal, 22)
                .padding(.top, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) {
                // `.fph`: the night bar with the page name in Amiri and a gold rule.
                Text("يُشغَّل الآن")
                    .font(.display(19, relativeTo: .headline))
                    .foregroundStyle(Theme.nightInk)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Theme.night)
                    .overlay(alignment: .bottom) { Theme.rgb(0xC9A24B).frame(height: 1.5) }
                    .overlay(alignment: .leading) {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.down").font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.rgb(0xE3C36A)).frame(width: 48, height: 48)
                        }
                        .buttonStyle(.plain)
                        .padding(.leading, 6)
                        .accessibilityLabel("إغلاق")
                    }
            }
            .background {
                ZStack {
                    Theme.surface
                    RadialGradient(colors: [Theme.rgb(0xC9A24B, 0.24), .clear], center: .top, startRadius: 0, endRadius: 420)
                }
                .ignoresSafeArea()
            }
            .presentationDragIndicator(.visible)
            .sheet(isPresented: $showCard) {
                ShareCardSheet(title: ref.track.night.map { "الليلة \(ArabicText.ordinalFeminine($0))" } ?? ref.track.title,
                               subtitle: [ref.track.subtitle, ref.collection.title].compactMap { $0 }.joined(separator: " · "))
                    .presentationDetents([.large])
            }
            .sensoryFeedback(.selection, trigger: player.chapterIndex)
            // The YouTube player may only play while it is visible.
            .onDisappear { if player.isYouTube, player.isPlaying { player.pause() } }
        } else {
            ContentUnavailableView("لا توجد تلاوة", systemImage: "waveform", description: Text("اختر تلاوة لتبدأ"))
        }
    }

    /// A YouTube-only recitation: YouTube's own player, large («مرئي») or compact («صوتي»).
    @ViewBuilder private func youTube(_ ref: TrackRef) -> some View {
        Picker("طريقة العرض", selection: $youTubeCompact) {
            Text("صوتي").tag(true)
            Text("مرئي").tag(false)
        }
        .pickerStyle(.segmented)
        if youTubeCompact {
            HStack(alignment: .center, spacing: 16) {
                YouTubeSurface(webView: player.youtube.webView)
                    .frame(width: 200, height: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                Image("Portrait")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 96, height: 96)
                    .clipShape(.circle)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity)
        } else {
            YouTubeSurface(webView: player.youtube.webView)
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        Text("من يوتيوب · يتوقف التشغيل عند إغلاق هذه الشاشة")
            .font(.ui(.caption))
            .foregroundStyle(Theme.secondaryText)
    }

    private func cover(_ ref: TrackRef) -> some View {
        PortraitArch(width: 210)
            .padding(.top, 26)
            .overlay(alignment: .bottom) {
                if let n = ref.track.night {
                    MoonBadge(night: n, size: 44).offset(y: 22)
                }
            }
            .padding(.bottom, ref.track.night == nil ? 0 : 18)
            .scaleEffect(player.isPlaying ? 1 : 0.94)
            .animation(.spring(duration: 0.4), value: player.isPlaying)
            .accessibilityHidden(true)
    }

    private func titles(_ ref: TrackRef) -> some View {
        VStack(spacing: 2) {
            Text(ref.track.night.map { "الليلة \(ArabicText.ordinalFeminine($0))" } ?? ref.track.title)
                .font(.display(26, relativeTo: .title2))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text([ref.collection.title, "الشيخ ناصر القطامي"].joined(separator: " · "))
                .font(.ui(.footnote))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    /// The surahs of this recitation as words; tap to jump.
    private var chapters: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 18) {
                    ForEach(Array(player.chapters.enumerated()), id: \.offset) { i, c in
                        Button { player.jump(toChapter: i) } label: {
                            Text(c.title)
                                .font(.ui(.callout, i == player.chapterIndex ? .bold : .regular))
                                .foregroundStyle(i == player.chapterIndex ? Color.primary : Theme.secondaryText)
                                .frame(minHeight: 44)
                        }
                        .buttonStyle(.plain)
                        .id(i)
                        .accessibilityLabel("انتقل إلى \(c.title)")
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onChange(of: player.chapterIndex) { _, i in
                if let i { withAnimation { proxy.scrollTo(i, anchor: .center) } }
            }
        }
    }

    /// The playhead. Apple: playback scrubbers do not mirror in right-to-left languages.
    private var scrubber: some View {
        VStack(spacing: 6) {
            Slider(value: Binding(get: { scrubbing ?? player.time },
                                  set: { scrubbing = $0 }),
                   in: 0...max(1, player.duration)) { editing in
                if !editing, let s = scrubbing { player.seek(to: s); scrubbing = nil }
            }
            .tint(Theme.rgb(0xC9A24B))
            HStack {
                Text(ArabicText.clock(scrubbing ?? player.time))
                Spacer()
                if player.isBuffering { Text("يُحمَّل…") }
                Spacer()
                Text("-" + ArabicText.clock(max(0, player.duration - (scrubbing ?? player.time))))
            }
            .font(.ui(.caption).monospacedDigit())
            .foregroundStyle(Theme.secondaryText)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("موضع التشغيل")
        .accessibilityValue("\(ArabicText.clock(player.time)) من \(ArabicText.clock(player.duration))")
        .accessibilityAdjustableAction { dir in
            player.skip(by: dir == .increment ? 15 : -15)
        }
    }

    /// Previous · play/pause · next. Not mirrored (media controls keep their direction).
    private var transport: some View {
        // `.tport`: a pearl card, five places, the gold play disc in the middle.
        HStack(alignment: .bottom, spacing: 0) {
            transportButton("backward.end.fill", "السابقة") { player.previous() }
            transportButton("gobackward.15", "١٥ ث") { player.skip(by: -15) }
            Button { player.togglePlay() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Theme.rgb(0x2A1C0A))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 68, height: 68)
                    .background(LinearGradient(colors: [Theme.rgb(0xF3D98C), Theme.rgb(0xC9A24B), Theme.rgb(0x8F6A22)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing), in: .circle)
                    .shadow(color: Theme.rgb(0xB8923F, 0.5), radius: 10, y: 8)
                    .frame(maxWidth: .infinity)
            }
            .accessibilityLabel(player.isPlaying ? "إيقاف مؤقت" : "تشغيل")
            transportButton("goforward.15", "١٥ ث") { player.skip(by: 15) }
            transportButton("forward.end.fill", "التالية") { player.next() }
        }
        .padding(.horizontal, 8)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Theme.rgb(0xC9A24B, 0.55), lineWidth: 1.5))
        .shadow(color: Theme.rgb(0x6E4F14, 0.16), radius: 14, y: 12)
        .buttonStyle(.plain)
        .foregroundStyle(Theme.ink)
        .environment(\.layoutDirection, .leftToRight)
        .sensoryFeedback(.impact(weight: .light), trigger: player.isPlaying)
    }

    /// السرعة · المؤقت · التكرار — each a word with its current state.
    private var options: some View {
        HStack {
            Menu {
                Picker("السرعة", selection: Binding(get: { player.rate }, set: { player.rate = $0 })) {
                    ForEach(PlayerService.rates, id: \.self) { r in Text(rateName(r)).tag(r) }
                }
            } label: { option("السرعة", rateName(player.rate)) }

            Spacer()

            Menu {
                Section("إيقاف التشغيل بعد") {
                    if !player.chapters.isEmpty {
                        Button("نهاية السورة") { player.setSleepTimer(.endOfChapter) }
                    }
                    Button("نهاية التلاوة") { player.setSleepTimer(.endOfTrack) }
                    Button("١٥ دقيقة") { player.setSleepTimer(minutes: 15) }
                    Button("٣٠ دقيقة") { player.setSleepTimer(minutes: 30) }
                    Button("ساعة") { player.setSleepTimer(minutes: 60) }
                }
                if player.sleepTimer != nil {
                    Button("إلغاء المؤقت", role: .destructive) { player.setSleepTimer(nil) }
                }
            } label: { option("المؤقت", player.sleepTimer?.label ?? "لا") }

            Spacer()

            Button { player.repeatsTrack.toggle() } label: {
                option("التكرار", player.repeatsTrack ? "التلاوة" : "لا")
            }
        }
        .buttonStyle(.plain)
        .padding(.vertical, 4)
    }

    private func transportButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 24))
                Text(label).font(.ui(.caption2))
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(.rect)
        }
        .accessibilityLabel(label)
    }

    /// `.pills`: each option a capsule; gold when it is on.
    private func option(_ name: String, _ value: String) -> some View {
        let on = value != "لا" && value != "عادية"
        return HStack(spacing: 4) {
            Text(name)
            Text(value).fontWeight(.semibold)
        }
        .font(.ui(.footnote))
        .foregroundStyle(on ? Theme.rgb(0xFFFAF0) : Theme.ink)
        .padding(.horizontal, 16)
        .frame(minHeight: 36)
        .background {
            if on { Capsule().fill(Theme.rgb(0xC9A24B)) } else { Capsule().strokeBorder(Theme.lineStrong, lineWidth: 1) }
        }
        .contentShape(.capsule)
        .accessibilityElement(children: .combine)
    }

    private func rateName(_ r: Float) -> String {
        r == 1 ? "عادية" : ArabicText.digits(String(format: r == 1.5 ? "%.1f" : "%.2f", r)
            .replacingOccurrences(of: ".", with: "٫")) + "×"
    }

    /// في المفضلة · تنزيل · علامة · مشاركة
    private func actions(_ ref: TrackRef) -> some View {
        let fav = context.isFavorite(ref.track.id)
        return HStack {
            Button(fav ? "في المفضلة" : "المفضلة") { context.toggleFavorite(ref.track.id) }
                .foregroundStyle(fav ? Theme.tint : Theme.secondaryText)
            Spacer()
            Group {
                if ref.track.isYouTube {
                    Text("يوتيوب")
                } else if downloads.downloaded.contains(ref.track.id) {
                    Text("منزّلة")
                } else if let p = downloads.progress[ref.track.id] {
                    Button("يُنزَّل \(ArabicText.digits(Int(p * 100)))٪") { downloads.cancel(ref.track.id) }
                } else {
                    Button("تنزيل") { downloads.download(ref.track, allowCellular: allowCellular) }
                }
            }
            .foregroundStyle(Theme.secondaryText)
            Spacer()
            Button(marked ? "حُفظت العلامة" : "علامة") {
                context.insert(Bookmark(trackID: ref.track.id, time: player.time))
                try? context.save()
                marked = true
            }
            .foregroundStyle(marked ? Theme.tint : Theme.secondaryText)
            .onChange(of: player.time) { old, new in if abs(new - old) > 3 { marked = false } }
            Spacer()
            Menu("مشاركة") {
                Button("بطاقة مصمّمة") { showCard = true }
                if let url = ref.track.streamURL {
                    ShareLink("رابط التلاوة", item: url, message: Text("\(ref.track.title) · \(ref.collection.title) — الشيخ ناصر القطامي"))
                }
            }
            .foregroundStyle(Theme.secondaryText)
        }
        .font(.ui(.subheadline, .medium))
        .buttonStyle(.plain)
        .frame(minHeight: 44)
    }
}
