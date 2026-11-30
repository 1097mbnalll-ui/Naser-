import NabaKit
import SwiftData
import SwiftUI

/// `.block-h`: a gold lozenge, the section name in Amiri, and an optional «عرض الكل».
struct SectionHeader: View {
    let title: String
    var link: String? = nil
    var route: Route? = nil
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Diamond(size: 9)
            Text(title)
                .font(.display(25, relativeTo: .title2))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            if let link, let route {
                NavigationLink(value: route) {
                    Text(link).font(.ui(.footnote, .semibold)).foregroundStyle(Theme.accent)
                }
            } else if let trailing {
                Text(trailing).font(.ui(.footnote, .semibold)).foregroundStyle(Theme.accent)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// `h3.grp`: a smaller group title inside a list (a month, a year).
struct GroupHeader: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Diamond(size: 7)
            Text(title).font(.display(21, relativeTo: .title3)).foregroundStyle(Theme.ink)
            if let detail {
                Text(detail).font(.ui(.caption, .medium)).foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 14)
        .padding(.bottom, 2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// The site's year seal: a dark disc in a gold ring, a faint eight-point star and the year in Ruqaa.
/// A year with a complete khatma gets the bright gold disc.
struct YearSeal: View {
    let year: Int
    var full: Bool = false
    var size: CGFloat = 80

    var body: some View {
        ZStack {
            Circle()
                .fill(full
                      ? RadialGradient(colors: [Theme.rgb(0xF6E09A), Theme.rgb(0xD0A94F), Theme.rgb(0x8F6A22)],
                                       center: UnitPoint(x: 0.35, y: 0.28), startRadius: 0, endRadius: size * 0.55)
                      : RadialGradient(colors: [Theme.rgb(0x4A3416), Theme.rgb(0x2A1C0A)],
                                       center: UnitPoint(x: 0.35, y: 0.28), startRadius: 0, endRadius: size * 0.5))
                .padding(size * 0.04)
            Circle().strokeBorder(Theme.brightGold, lineWidth: size * 0.016).padding(size * 0.048)
            if full { Circle().strokeBorder(Theme.brightGold, lineWidth: size * 0.006).padding(size * 0.074) }
            Circle().strokeBorder(Theme.rgb(0xC9A24B, 0.55), lineWidth: size * 0.006).padding(size * 0.14)
            ForEach([0.0, 45.0], id: \.self) { angle in
                Rectangle()
                    .strokeBorder(Theme.rgb(0xC9A24B, 0.28), lineWidth: size * 0.007)
                    .frame(width: size * 0.424, height: size * 0.424)
                    .rotationEffect(.degrees(angle))
            }
            ForEach(0..<4, id: \.self) { i in
                Rectangle()
                    .fill(Theme.brightGold)
                    .frame(width: size * 0.034, height: size * 0.034)
                    .rotationEffect(.degrees(45))
                    .offset(y: -size * 0.405)
                    .rotationEffect(.degrees(Double(i) * 90))
            }
            Ellipse()
                .fill(LinearGradient(colors: [.white.opacity(0.18), .clear], startPoint: .top, endPoint: .bottom))
                .frame(width: size * 0.68, height: size * 0.4)
                .offset(y: -size * 0.22)
            Text(ArabicText.digits(year))
                .font(.custom("ArefRuqaa-Bold", size: size * 0.24))
                .foregroundStyle(full ? AnyShapeStyle(Theme.rgb(0x2A1C0A)) : AnyShapeStyle(Theme.brightGold))
                .shadow(color: .black.opacity(full ? 0 : 0.55), radius: 0, y: 1)
                .offset(y: size * 0.03)
        }
        .frame(width: size, height: size)
        .shadow(color: full ? Theme.rgb(0xE2C26F, 0.55) : Theme.rgb(0x2A1C0A, 0.28), radius: full ? 8 : 6, y: full ? 0 : 6)
        .accessibilityHidden(true)
    }
}

/// «عبر السنين»: the seals on a gold thread, one per year.
struct YearRail: View {
    struct Item: Identifiable {
        let year: Int
        let count: Int
        let full: Bool
        let route: Route
        var id: Int { year }
    }

    let items: [Item]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 0) {
                ForEach(items) { item in
                    NavigationLink(value: item.route) {
                        VStack(spacing: 2) {
                            YearSeal(year: item.year, full: item.full)
                            Text(countText(item.count))
                                .font(.ui(.caption, .semibold))
                                .foregroundStyle(Theme.rgb(0x7A5A1C))
                                .padding(.top, 4)
                            Text(item.full ? "ختمة كاملة" : "\(ArabicText.digits(gregorian(item.year)))م")
                                .font(.ui(.caption2, item.full ? .semibold : .regular))
                                .foregroundStyle(item.full ? Theme.rgb(0x9A722A) : Theme.muted)
                        }
                        .frame(width: 96)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel("عام \(ArabicText.digits(item.year))هـ، \(countText(item.count))")
                }
            }
            .background(alignment: .top) {
                thread
                    .frame(height: 1)
                    .padding(.top, 40)
            }
            .padding(.horizontal, Theme.horizontalMargin)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Theme.horizontalMargin)
    }

    /// The gold thread the seals hang on, fading at both ends.
    private var thread: LinearGradient {
        let gold = Theme.rgb(0xB8923F)
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: gold.opacity(0), location: 0),
            Gradient.Stop(color: gold, location: 0.06),
            Gradient.Stop(color: gold, location: 0.94),
            Gradient.Stop(color: gold.opacity(0), location: 1),
        ]
        return LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing)
    }

    private func countText(_ n: Int) -> String {
        let d = ArabicText.digits(n)
        return n == 1 ? "\(d) مقطع" : n == 2 ? "\(d) مقطعان" : n <= 10 ? "\(d) مقاطع" : "\(d) مقطعًا"
    }

    /// The Gregorian year a Hijri year mostly falls in.
    private func gregorian(_ h: Int) -> Int { Int((Double(h) * 0.970229 + 621.5643).rounded()) }
}

/// The moon as it looks on night `night` of the lunar month: a thin crescent first, full in the middle.
struct MoonShape: Shape {
    let night: Int

    func path(in rect: CGRect) -> Path {
        let f = Double(night) / 30
        let k = cos(2 * .pi * f)          // 1 = new, -1 = full
        let r = min(rect.width, rect.height) / 2
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let waxing = f < 0.5
        var p = Path()
        // The lit half-disc…
        p.addArc(center: c, radius: r, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: !waxing)
        // …closed by the terminator: half an ellipse of width |k|·r, from the bottom back to the top.
        // It bulges toward the lit side for a crescent and away from it past the half moon.
        let rx = abs(k) * r
        let side: Double = (waxing ? 1 : -1) * (k > 0 ? 1 : -1)
        let steps = 32
        for i in 0...steps {
            let phi = Double.pi / 2 - Double(i) / Double(steps) * .pi
            p.addLine(to: CGPoint(x: c.x + side * rx * cos(phi), y: c.y + r * sin(phi)))
        }
        p.closeSubpath()
        return p
    }
}

/// The moon of a Ramadan night: a dim disc with the lit part in gold, glowing like the site's.
struct MoonBadge: View {
    let night: Int
    var size: CGFloat = 22

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.line.opacity(0.62))
                .overlay(Circle().strokeBorder(Theme.lineStrong.opacity(0.5), lineWidth: 1))
            MoonShape(night: night)
                .fill(LinearGradient(colors: [Theme.rgb(0xF3DC97), Theme.rgb(0xE3C36A), Theme.rgb(0xB98F38)],
                                     startPoint: .top, endPoint: .bottom))
        }
        .frame(width: size, height: size)
        .shadow(color: Theme.rgb(0xB08630, 0.5), radius: 4, y: 2)
        .environment(\.layoutDirection, .leftToRight) // the sky does not mirror
        .accessibilityHidden(true)
    }
}

/// One recitation as the site draws it: a card, a gold eight-point seal as the play button
/// (the night's moon on Ramadan rows), the title in Amiri and its details in a quiet line.
struct TrackRow: View {
    let ref: TrackRef
    var number: String? = nil
    var title: String? = nil
    var detail: String? = nil
    /// Draw the moon of this Ramadan night as the play button.
    var moon: Int? = nil

    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads

    private var isCurrent: Bool { player.current?.track.id == ref.track.id }

    var body: some View {
        HStack(spacing: 12) {
            playMark
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let number, !number.trimmingCharacters(in: .whitespaces).isEmpty, moon == nil {
                        Text(number)
                            .font(.display(20, relativeTo: .title3))
                            .foregroundStyle(Theme.accent)
                    }
                    Text(title ?? ref.track.title)
                        .font(.display(19, relativeTo: .headline))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                if let status {
                    Text(status)
                        .font(.ui(.caption, isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? Theme.accent : Theme.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            Text(ArabicText.shortDuration(seconds: ref.track.duration))
                .font(.ui(.caption))
                .foregroundStyle(Theme.muted)
        }
        .padding(.vertical, 10)
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .background(cardFill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
            .strokeBorder(isCurrent ? Theme.lineStrong : Theme.line, lineWidth: 1))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Theme.lineStrong.opacity(isCurrent ? 0.38 : 0.16), lineWidth: 1)
            .padding(4)
            .allowsHitTesting(false))
        .shadow(color: Theme.rgb(0x5A3E0E, isCurrent ? 0.35 : 0.22), radius: 9, y: 8)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var cardFill: AnyShapeStyle {
        if isCurrent { return AnyShapeStyle(Theme.goldSoft) }
        return AnyShapeStyle(LinearGradient(colors: [Theme.surface, Theme.surface.mix(with: Theme.brassSoft, by: 0.18)],
                                            startPoint: .top, endPoint: .bottom))
    }

    @ViewBuilder private var playMark: some View {
        let symbol = isCurrent && player.isPlaying ? "pause.fill" : "play.fill"
        if let moon {
            ZStack(alignment: .bottomLeading) {
                MoonBadge(night: moon, size: 46)
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.rgb(0x1A1209))
                    .frame(width: 22, height: 22)
                    .background(LinearGradient(colors: [Theme.rgb(0xF3DC97), Theme.rgb(0xE3C36A), Theme.rgb(0xB98F38)],
                                               startPoint: .top, endPoint: .bottom), in: .circle)
                    .shadow(color: .black.opacity(0.3), radius: 3, y: 2)
                    .offset(x: -4, y: 4)
            }
            .frame(width: 56, height: 56)
        } else {
            ZStack {
                if isCurrent {
                    EightPointSeal(fill: Theme.gold, stroke: .clear, turned: player.isPlaying)
                } else {
                    EightPointSeal(fill: Theme.surface, stroke: Theme.lineStrong)
                }
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(isCurrent ? Theme.onGold : Theme.accent)
            }
            .frame(width: 48, height: 48)
            .animation(.spring(duration: 0.5), value: player.isPlaying)
        }
    }

    /// Status is a word, never an icon.
    private var status: String? {
        if isCurrent { return player.isPlaying ? "تُشغَّل الآن" : "متوقفة" }
        if app.newTrackIDs.contains(ref.track.id) { return ["جديد", detail].compactMap { $0 }.joined(separator: " · ") }
        if let p = downloads.progress[ref.track.id] { return "يُنزَّل \(ArabicText.digits(Int(p * 100)))٪" }
        var parts: [String] = []
        if let detail { parts.append(detail) }
        if downloads.downloaded.contains(ref.track.id) { parts.append("منزّلة") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

extension View {
    /// A track card inside a `List`: no row background or separator, the site's spacing.
    func trackListRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 5, leading: Theme.horizontalMargin, bottom: 5, trailing: Theme.horizontalMargin))
    }

    /// A list styled like a site page: lattice ground, no system background.
    func siteList() -> some View {
        self
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .siteBackground()
    }
}

/// Long press on any recitation: the secondary actions live here.
struct TrackContextMenu: ViewModifier {
    let ref: TrackRef
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.modelContext) private var context
    @AppStorage("allowCellularDownloads") private var allowCellular = true

    func body(content: Content) -> some View {
        content.contextMenu {
            Button("تشغيل بعد الحالية") { player.playNext(ref) }
            Button(context.isFavorite(ref.track.id) ? "إزالة من المفضلة" : "إضافة إلى المفضلة") {
                context.toggleFavorite(ref.track.id)
            }
            Menu("إضافة إلى قائمة") {
                let lists = (try? context.fetch(FetchDescriptor<Playlist>(sortBy: [SortDescriptor(\.createdAt)]))) ?? []
                ForEach(lists) { list in
                    Button(list.name) {
                        if !list.trackIDs.contains(ref.track.id) { list.trackIDs.append(ref.track.id) }
                        try? context.save()
                    }
                }
                Button("قائمة جديدة") {
                    let n = lists.count + 1
                    context.insert(Playlist(name: "قائمتي \(ArabicText.digits(n))", trackIDs: [ref.track.id]))
                    try? context.save()
                }
            }
            if ref.track.isYouTube {
                // YouTube recitations stream only.
            } else if downloads.downloaded.contains(ref.track.id) {
                Button("حذف التنزيل", role: .destructive) { downloads.remove(ref.track.id) }
            } else if downloads.isDownloading(ref.track.id) {
                Button("إيقاف التنزيل") { downloads.cancel(ref.track.id) }
            } else {
                Button("تنزيل") { downloads.download(ref.track, allowCellular: allowCellular) }
            }
            if let url = ref.track.streamURL {
                ShareLink("مشاركة", item: url, subject: Text(ref.track.title),
                          message: Text("\(ref.track.title) · \(ref.collection.title) — الشيخ ناصر القطامي"))
            }
        }
    }
}

extension View {
    func trackMenu(_ ref: TrackRef) -> some View { modifier(TrackContextMenu(ref: ref)) }
}

/// Resolves a navigation route to its screen.
struct RouteView: View {
    let route: Route

    var body: some View {
        switch route {
        case .collection(let c): CollectionView(collection: c)
        case .allCollections(let k): AllCollectionsView(kind: k)
        case .surah(let s): SurahView(surah: s)
        case .surahs: SurahListView()
        case .releases: ReleasesListView()
        case .playlist(let id): PlaylistView(id: id)
        }
    }
}
