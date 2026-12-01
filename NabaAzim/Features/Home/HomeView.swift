import NabaKit
import SwiftData
import SwiftUI
import UIKit

/// «الرئيسية»: the brand on one line, the sheikh's small square portrait, then one card for
/// «الآن», one strip for the prayer and the daily wird, the sections, the years and what is new.
/// Ramadan, «نفحات» and the surahs have their own tabs, so the home page does not repeat them.
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(LocationStore.self) private var location
    @Query(sort: \ListeningRecord.updatedAt, order: .reverse) private var records: [ListeningRecord]

    var body: some View {
        @Bindable var app = app
        NavigationStack(path: $app.homePath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Hero()
                    TimelineView(.periodic(from: .now, by: 300)) { context in
                        NowCard(resume: player.current == nil ? lastUnfinished : nil,
                                moment: ListeningMoment(date: context.date, prayers: location.times(on: context.date)))
                    }
                    TodayStrip()
                    VStack(alignment: .leading, spacing: 10) {
                        SectionHeader(title: "الأقسام")
                        HStack(spacing: 10) {
                            PhotoTile(title: "تلاوات الفروض", meta: fardDetail, image: "DoorFard",
                                      focus: .trailing, route: .allCollections(.fard))
                            PhotoTile(title: "التراويح", meta: ramadanDetail, image: "DoorRamadan",
                                      focus: .leading, route: .allCollections(.ramadan))
                        }
                        HStack(spacing: 10) {
                            MiniTile(title: "الإصدارات", meta: releasesDetail, route: .releases)
                            MiniTile(title: "المصحف المرتّل", meta: mushafDetail, route: .allCollections(.mushaf))
                        }
                    }
                    if !yearItems.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeader(title: "عبر السنين")
                            YearRail(items: yearItems)
                        }
                    }
                    if !newRefs.isEmpty { NewSection(refs: newRefs) }
                    SiteFooter()
                }
                .padding(.horizontal, Theme.horizontalMargin)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) { SiteHeader() }
            .siteBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
    }

    /// «الجديد منذ آخر زيارة»
    private var newRefs: [TrackRef] {
        app.newTrackIDs.compactMap { app.index.ref(trackID: $0) }
            .sorted { ($0.year ?? 0) > ($1.year ?? 0) }
    }

    private var lastUnfinished: ResumePoint? {
        for r in records where !r.isFinished {
            if let ref = app.index.ref(trackID: r.trackID) { return ResumePoint(record: r, ref: ref) }
        }
        return nil
    }

    /// One seal per Hijri year: the Ramadan year if there is one, else that year's prayers.
    private var yearItems: [YearRail.Item] {
        var byYear: [Int: (count: Int, ramadan: CatalogCollection?, other: CatalogCollection?)] = [:]
        for c in app.index.ramadanYears + app.index.fardYears {
            guard let y = c.year else { continue }
            var e = byYear[y] ?? (0, nil, nil)
            e.count += c.tracks.count
            if c.kind == .ramadan { e.ramadan = c } else if e.other == nil { e.other = c }
            byYear[y] = e
        }
        return byYear.keys.sorted().compactMap { y in
            guard let e = byYear[y], let target = e.ramadan ?? e.other else { return nil }
            return YearRail.Item(year: y, count: e.count, full: (e.ramadan?.nightCount ?? 0) >= 29,
                                 route: .collection(target))
        }
    }

    private var fardDetail: String {
        let prayers = app.index.fardYears.reduce(0) { $0 + $1.tracks.count }
        return ArabicText.count(prayers, .prayer)
    }

    private var ramadanDetail: String {
        let years = Set(app.index.ramadanYears.compactMap(\.year)).count
        return ArabicText.count(years, .year)
    }

    private var mushafDetail: String {
        "\(ArabicText.count(app.index.collections(.mushaf).count, .mushaf)) من رمضان"
    }

    private var releasesDetail: String {
        ArabicText.count(app.index.releases.count, .recitation)
    }
}

/// The last recording left unfinished.
private struct ResumePoint {
    let record: ListeningRecord
    let ref: TrackRef
}

// MARK: - Header

/// The round logo and «نَبَأٌ عَظِيم» on one line, with search and the moon as small round buttons.
private struct SiteHeader: View {
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var scheme
    @AppStorage("appearance") private var appearance: Appearance = .system

    var body: some View {
        HStack(spacing: 10) {
            SiteLogo(size: 40)
            Text("نَبَأٌ عَظِيم")
                .font(.display(26, relativeTo: .title))
                .foregroundStyle(Theme.bronze)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            roundButton(systemImage: "magnifyingglass", label: "بحث") { app.isShowingSearch = true }
            roundButton(systemImage: scheme == .dark ? "sun.max" : "moon",
                        label: scheme == .dark ? "الوضع الفاتح" : "الوضع الليلي") {
                withAnimation { appearance = scheme == .dark ? .light : .dark }
            }
        }
        .padding(.horizontal, Theme.horizontalMargin)
        .padding(.top, 2)
        .padding(.bottom, 8)
        .background {
            Rectangle().fill(.ultraThinMaterial)
                .overlay(Theme.surface.opacity(0.82))
                .ignoresSafeArea(edges: .top)
        }
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [Theme.lineStrong.opacity(0), Theme.lineStrong, Theme.lineStrong.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
                .frame(height: 1)
                .opacity(0.7)
        }
    }

    private func roundButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40)
                .background(Theme.surface, in: .circle)
                .overlay(Circle().strokeBorder(Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

// MARK: - Logo and hero

/// The site's round emblem (its logo image), ringed in gold.
struct SiteLogo: View {
    var size: CGFloat = 52

    var body: some View {
        Group {
            if let ui = Self.image {
                Image(uiImage: ui).resizable().scaledToFill()
            } else {
                Image("Portrait").resizable().scaledToFill()
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
        .overlay(Circle().strokeBorder(Theme.rgb(0xC9A24B), lineWidth: 1.5))
        .padding(2.5)
        .overlay(Circle().strokeBorder(Theme.surface.opacity(0.8), lineWidth: 2.5))
        .shadow(color: Theme.rgb(0x6E4F14, 0.28), radius: 4, y: 3)
        .accessibilityHidden(true)
    }

    @MainActor static let image: UIImage? = Bundle.main.path(forResource: "Logo", ofType: "webp").flatMap(UIImage.init(contentsOfFile:))
}

// MARK: - Hero

/// The sheikh's portrait as a small square in a gold frame with a pearl ring, centred at the top.
private struct Hero: View {
    var body: some View {
        Image("Portrait")
            .resizable()
            .scaledToFill()
            .saturation(0.92)
            .scaleEffect(1.35, anchor: UnitPoint(x: 0.48, y: 0.1))
            .frame(width: 104, height: 104)
            .clipShape(.rect(cornerRadius: 22))
            .padding(4)
            .background(
                LinearGradient(colors: [Theme.rgb(0x6E4F14), Theme.rgb(0xC9A24B), Theme.rgb(0x8F6A22), Theme.rgb(0xB8913A)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                in: .rect(cornerRadius: 26)
            )
            .padding(6)
            .background(Theme.surface.opacity(0.8), in: .rect(cornerRadius: 32))
            .shadow(color: Theme.rgb(0x6E4F14, 0.22), radius: 12, y: 12)
            .frame(maxWidth: .infinity)
            .padding(.top, 8)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("الشيخ ناصر القطامي")
    }
}

/// `.portrait`: gold arch frame, a pearl ring around it, the photo inside with a fine inner
/// line, a dark fade at the foot carrying the verse, and the eight-point star on top.
struct PortraitArch: View {
    var width: CGFloat = 280
    @State private var zoom = false

    var body: some View {
        let height = width * 4.25 / 3
        ZStack(alignment: .top) {
            // The glow behind the arch.
            RadialGradient(colors: [Theme.rgb(0xD9B45E, 0.3), .clear], center: .center, startRadius: 0, endRadius: width * 0.8)
                .frame(width: width + 120, height: height + 92)
                .blur(radius: 8)
                .offset(y: -46)

            ZStack(alignment: .bottom) {
                Image("Portrait")
                    .resizable()
                    .scaledToFill()
                    .saturation(0.92)
                    .contrast(1.03)
                    .scaleEffect(zoom ? 1.1 : 1.02, anchor: UnitPoint(x: 0.5, y: 0.3))
                    .frame(width: width - 12, height: height - 12, alignment: .top)
                    .clipped()
                    .overlay { footFade }
                VStack(spacing: 2) {
                    Text("وَرَتِّلِ الْقُرْآنَ تَرْتِيلًا")
                        .font(.amiri(22, relativeTo: .title3))
                        .foregroundStyle(Theme.rgb(0xF6E6B8))
                        .shadow(color: .black.opacity(0.6), radius: 6, y: 2)
                }
                .padding(.bottom, 22)
            }
            .frame(width: width - 12, height: height - 12)
            .background(Theme.rgb(0x2A1D0C))
            .clipShape(ArchShape(bottomRadius: 21))
            .overlay(ArchShape(bottomRadius: 14).inset(by: 10).stroke(Theme.rgb(0xFFF0C8, 0.55), lineWidth: 1))
            .padding(6)
            .background(Theme.gold, in: ArchShape(bottomRadius: 26))
            .background(
                ArchShape(bottomRadius: 35)
                    .fill(Theme.surface.opacity(0.72))
                    .overlay(ArchShape(bottomRadius: 35).stroke(Theme.lineStrong.opacity(0.45), lineWidth: 1))
                    .padding(-9)
            )
            .shadow(color: Theme.rgb(0x6E4F14, 0.28), radius: 30, y: 30)
            .frame(width: width, height: height)

            ArchStar()
                .frame(width: 42, height: 42)
                .offset(y: -21)
        }
        .frame(width: width, height: height)
        .onAppear {
            withAnimation(.easeInOut(duration: 26).repeatForever(autoreverses: true)) { zoom = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("الشيخ ناصر القطامي على المنبر. وَرَتِّلِ الْقُرْآنَ تَرْتِيلًا")
    }

    /// The dark fade at the foot of the photo that carries the verse.
    private var footFade: LinearGradient {
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: Theme.rgb(0x160F07, 0.92), location: 0),
            Gradient.Stop(color: Theme.rgb(0x160F07, 0.55), location: 0.22),
            Gradient.Stop(color: Color.clear, location: 0.46),
        ]
        return LinearGradient(stops: stops, startPoint: .bottom, endPoint: .top)
    }
}

/// The star on the arch: two gold squares with a pearl edge and a pearl dot.
private struct ArchStar: View {
    var body: some View {
        let gold = LinearGradient(colors: [Theme.rgb(0xF0D78C), Theme.rgb(0xC9A24B), Theme.rgb(0x8F6A22)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        ZStack {
            ForEach([0.0, 45.0], id: \.self) { a in
                Rectangle().fill(gold)
                    .overlay(Rectangle().strokeBorder(Theme.rgb(0xFFF6DC), lineWidth: 0.8))
                    .frame(width: 23, height: 23)
                    .rotationEffect(.degrees(a))
            }
            Circle().fill(Theme.rgb(0xFFF6DC)).frame(width: 9, height: 9)
        }
        .shadow(color: Theme.rgb(0x6E4F14, 0.35), radius: 4, y: 4)
        .accessibilityHidden(true)
    }
}

// MARK: - «الآن»

/// One card for the moment: finish what was left unfinished, or what suits this time
/// (in Ramadan that is tonight's night across the years). Chips switch between the two.
private struct NowCard: View {
    let resume: ResumePoint?
    let moment: ListeningMoment
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @State private var showSuggestions = false

    var body: some View {
        let s = SuggestionEngine.suggest(for: moment, in: app.index, limit: 3)
        let suggesting = resume == nil || showSuggestions
        if resume != nil || !s.items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "الآن", trailing: s.label)
                VStack(alignment: .leading, spacing: 12) {
                    if suggesting, let first = s.items.first {
                        row(label: first.reason, title: first.title, detail: first.detail) {
                            player.play(first.ref, queue: s.items.map(\.ref), resume: false)
                        }
                        .trackMenu(first.ref)
                        ForEach(s.items.dropFirst()) { item in
                            Divider().overlay(Theme.line)
                            Button { player.play(item.ref, queue: s.items.map(\.ref), resume: false) } label: {
                                HStack(spacing: 10) {
                                    Diamond(size: 6)
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(item.title).font(.display(17, relativeTo: .headline)).foregroundStyle(Theme.ink).lineLimit(1)
                                        Text(item.detail).font(.ui(.caption)).foregroundStyle(Theme.muted).lineLimit(1)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "play.fill").font(.system(size: 12)).foregroundStyle(Theme.accent)
                                }
                                .contentShape(.rect)
                            }
                            .buttonStyle(PressableStyle())
                            .trackMenu(item.ref)
                        }
                    } else if let resume {
                        row(label: "أكمل الاستماع", title: title(of: resume.ref),
                            detail: ArabicText.remaining(seconds: Int(resume.record.remaining))) {
                            player.play(resume.ref)
                        }
                        .trackMenu(resume.ref)
                        ProgressView(value: resume.record.progress)
                            .tint(Theme.accent)
                            .environment(\.layoutDirection, .rightToLeft)
                    }
                    if resume != nil, !s.items.isEmpty {
                        HStack(spacing: 8) {
                            chip("أكمل", on: !suggesting) { showSuggestions = false }
                            chip(s.label, on: suggesting) { showSuggestions = true }
                        }
                    }
                }
                .cardBox(cornerRadius: 20, padding: 14)
            }
        }
    }

    private func row(label: String, title: String, detail: String, play: @escaping () -> Void) -> some View {
        Button(action: play) {
            HStack(spacing: 12) {
                ZStack {
                    EightPointSeal(fill: Theme.gold, stroke: .clear)
                    Image(systemName: "play.fill").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.onGold)
                }
                .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 1) {
                    Text(label).font(.ui(.caption, .bold)).foregroundStyle(Theme.accent)
                    Text(title).font(.display(19, relativeTo: .headline)).foregroundStyle(Theme.ink).lineLimit(1)
                    Text(detail).font(.ui(.caption)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(label): \(title)")
    }

    private func chip(_ text: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Text(text)
                .font(.ui(.caption, .bold))
                .foregroundStyle(on ? Theme.bg : Theme.ink)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(on ? Theme.ink : Theme.sunk, in: .capsule)
        }
        .buttonStyle(.plain)
    }

    private func title(of ref: TrackRef) -> String {
        [ref.track.night.map { "الليلة \(ArabicText.digits($0))" } ?? ref.track.title,
         ref.year.map { "\(ref.collection.kind == .ramadan ? "رمضان " : "")\(ArabicText.digits($0))" }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

// MARK: - Prayer and wird

/// One strip: the next prayer with the time left, beside today's wird ring.
/// Tapping the prayer side opens all of today's times.
private struct TodayStrip: View {
    @Environment(LocationStore.self) private var location
    @Query private var days: [DailyListening]
    @AppStorage("wirdGoal") private var goal = 20
    @State private var showTimes = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { ctx in
            let times = location.times(on: ctx.date)
            let next = times.next(after: ctx.date)
            let nextTime = next.map { times.time($0) }
                ?? location.times(on: ctx.date.addingTimeInterval(86_400)).time(.fajr)
            let nextName = next?.arabic ?? PrayerTimes.Prayer.fajr.arabic
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Button { withAnimation(.snappy) { showTimes.toggle() } } label: {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(nextName) بعد").font(.ui(.caption, .medium)).foregroundStyle(Theme.muted)
                            Text(left(until: nextTime, from: ctx.date))
                                .font(.display(21, relativeTo: .title3)).foregroundStyle(Theme.ink)
                            HStack(spacing: 4) {
                                Text("\(ArabicText.clockTime(nextTime)) · \(location.coordinate.name)")
                                Image(systemName: showTimes ? "chevron.up" : "chevron.down").font(.system(size: 9, weight: .bold))
                            }
                            .font(.ui(.caption, .bold)).foregroundStyle(Theme.accent)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(nextName) بعد \(left(until: nextTime, from: ctx.date))، اضغط لعرض مواقيت اليوم")
                    Rectangle().fill(Theme.line).frame(width: 1)
                    wird
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                .fixedSize(horizontal: false, vertical: true)
                if showTimes {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                        ForEach(PrayerTimes.Prayer.allCases, id: \.self) { p in
                            let on = p == next
                            VStack(spacing: 0) {
                                Text(p.arabic).font(.ui(.caption, .medium))
                                    .foregroundStyle(on ? Theme.onGold : Theme.muted)
                                Text(ArabicText.clockTime(times.time(p)))
                                    .font(.ui(.subheadline, .semibold))
                                    .foregroundStyle(on ? Theme.onGold : Theme.ink)
                                    .monospacedDigit()
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background {
                                if on {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.gold)
                                } else {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.sunk)
                                }
                            }
                        }
                    }
                    .padding(12)
                    .transition(.opacity)
                }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
            .shadow(color: Theme.rgb(0x6E4F14, 0.08), radius: 15, y: 10)
        }
    }

    private var wird: some View {
        let byDay = Dictionary(days.map { ($0.day, $0.seconds) }, uniquingKeysWith: +)
        let today = Int((byDay[Wird.dayKey(.now)] ?? 0) / 60)
        return HStack(spacing: 10) {
            ZStack {
                Circle().stroke(Theme.sunk, lineWidth: 5)
                Circle()
                    .trim(from: 0, to: min(1, Double(today) / Double(max(goal, 1))))
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 42, height: 42)
            .environment(\.layoutDirection, .leftToRight)
            VStack(alignment: .leading, spacing: 1) {
                Text("وِردك اليوم").font(.ui(.caption, .medium)).foregroundStyle(Theme.muted)
                Text(ArabicText.count(today, .minute)).font(.display(19, relativeTo: .headline)).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(today >= goal ? "أتممته" : "من \(ArabicText.digits(goal))").font(.ui(.caption, .bold)).foregroundStyle(Theme.accent)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func left(until date: Date, from now: Date) -> String {
        let minutes = max(1, Int(date.timeIntervalSince(now) / 60))
        if minutes < 60 { return ArabicText.count(minutes, .minute) }
        return ArabicText.shortDuration(seconds: minutes * 60)
    }
}

// MARK: - Sections

/// A photo card for a section: the picture, a dark fade, the name in pearl type.
private struct PhotoTile: View {
    let title: String
    let meta: String
    let image: String
    let focus: Alignment
    let route: Route

    var body: some View {
        NavigationLink(value: route) {
            ZStack(alignment: .bottomLeading) {
                GeometryReader { geo in
                    Image(image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height, alignment: focus)
                        .clipped()
                        .colorMultiply(Theme.rgb(0xF2DFC0))
                        .saturation(0.85)
                }
                LinearGradient(colors: [.clear, Theme.rgb(0x1E1406, 0.9)], startPoint: UnitPoint(x: 0.5, y: 0.35), endPoint: .bottom)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(.display(20, relativeTo: .headline))
                        .foregroundStyle(Theme.rgb(0xFBF3DC))
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text(meta)
                        .font(.ui(.caption2, .semibold))
                        .foregroundStyle(Theme.rgb(0xEAD9A8))
                        .lineLimit(1)
                }
                .padding(12)
            }
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.lineStrong.opacity(0.6), lineWidth: 1))
            .shadow(color: Theme.rgb(0x241706, 0.22), radius: 12, y: 10)
        }
        .buttonStyle(PressableStyle())
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)، \(meta)")
        .accessibilityAddTraits(.isButton)
    }
}

/// A small card for a section: a little gold arch and the name.
private struct MiniTile: View {
    let title: String
    let meta: String
    let route: Route

    var body: some View {
        NavigationLink(value: route) {
            HStack(spacing: 10) {
                ArchShape(bottomRadius: 5)
                    .fill(Theme.brassSoft)
                    .overlay(ArchShape(bottomRadius: 5).stroke(Theme.lineStrong, lineWidth: 1.5))
                    .frame(width: 28, height: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.display(18, relativeTo: .headline)).foregroundStyle(Theme.ink).lineLimit(1)
                    Text(meta).font(.ui(.caption2, .semibold)).foregroundStyle(Theme.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 60)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)، \(meta)")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - New

/// «الجديد»: recordings added since the app was last opened, as a row of small cards.
private struct NewSection: View {
    let refs: [TrackRef]
    @Environment(PlayerService.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "الجديد منذ آخر زيارة", trailing: ArabicText.count(refs.count, .recitation))
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(refs.prefix(12)) { ref in
                        Button { player.play(ref, queue: refs) } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("جديد")
                                    .font(.ui(.caption2, .heavy))
                                    .foregroundStyle(Theme.onGold)
                                    .padding(.horizontal, 7).padding(.vertical, 1)
                                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 6))
                                Text(ref.track.title)
                                    .font(.display(17, relativeTo: .headline))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                                Spacer(minLength: 0)
                                Text(ref.collection.title).font(.ui(.caption2)).foregroundStyle(Theme.muted).lineLimit(1)
                            }
                            .frame(width: 140, height: 104, alignment: .topLeading)
                            .cardBox(cornerRadius: 16, padding: 12)
                        }
                        .buttonStyle(PressableStyle())
                        .trackMenu(ref)
                    }
                }
                .padding(.horizontal, Theme.horizontalMargin)
                .padding(.vertical, 8)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Theme.horizontalMargin)
        }
    }
}

/// One quiet line at the foot of the page.
private struct SiteFooter: View {
    var body: some View {
        VStack(spacing: 8) {
            OrnamentDivider()
            Text("نَبَأٌ عَظِيم · تلاوات الشيخ ناصر القطامي. التسجيلات مستضافة لدى مصادرها.")
                .font(.ui(.caption2)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }
}
