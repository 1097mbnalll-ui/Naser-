import NabaKit
import SwiftData
import SwiftUI
import UIKit

/// «الرئيسية», laid out like the site's home: the brand and search on top, the sheikh in the
/// mihrab arch, the photo doors to Ramadan and the prayers, the years as seals, then today.
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(LocationStore.self) private var location
    @Query(sort: \ListeningRecord.updatedAt, order: .reverse) private var records: [ListeningRecord]

    var body: some View {
        @Bindable var app = app
        NavigationStack(path: $app.homePath) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                    Hero()
                    if player.current == nil, let last = lastUnfinished {
                        ResumeCard(record: last.record, ref: last.ref)
                    }
                    if let night = ramadanNight, !app.index.night(night).isEmpty {
                        TonightRail(night: night)
                    }
                    VStack(spacing: 10) {
                        HStack(spacing: 10) {
                            PhotoDoor(kicker: "التراويح والقيام وأدعية الليالي", title: "ليالي رمضان",
                                      meta: ramadanDetail, image: "DoorRamadan", focus: UnitPoint(x: 0.22, y: 0.3),
                                      route: .allCollections(.ramadan))
                            PhotoDoor(kicker: "الفجريات والمغربيات والعشائيات", title: "تلاوات الفروض",
                                      meta: fardDetail, image: "DoorFard", focus: UnitPoint(x: 0.55, y: 0.4),
                                      route: .allCollections(.fard))
                        }
                        HStack(spacing: 10) {
                            ArchDoor(kicker: "مصاحف مرتّلة من رمضان", title: "المصحف", meta: mushafDetail,
                                     route: .allCollections(.mushaf))
                            ArchDoor(kicker: "تسجيلات مختارة", title: "الإصدارات", meta: releasesDetail,
                                     route: .releases)
                        }
                    }
                    if !yearItems.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionHeader(title: "عبر السنين")
                            YearRail(items: yearItems)
                        }
                    }
                    VStack(spacing: 14) {
                        PrayerPanel()
                        WirdPanel().panelBox()
                    }
                    if !newRefs.isEmpty { NewSection(refs: newRefs) }
                    TimelineView(.periodic(from: .now, by: 300)) { context in
                        SuggestionsSection(moment: ListeningMoment(date: context.date, prayers: location.times(on: context.date)))
                    }
                    NafahatSection()
                    NavigationLink(value: Route.surahs) {
                        Text("تصفّح حسب السورة")
                    }
                    .buttonStyle(OutlineButtonStyle())
                    .frame(maxWidth: .infinity)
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

    private var lastUnfinished: (record: ListeningRecord, ref: TrackRef)? {
        for r in records where !r.isFinished {
            if let ref = app.index.ref(trackID: r.trackID) { return (r, ref) }
        }
        return nil
    }

    /// Tonight's number while it is Ramadan (Umm al-Qura), else nil.
    private var ramadanNight: Int? {
        var hijri = Calendar(identifier: .islamicUmmAlQura)
        hijri.timeZone = .current
        let c = hijri.dateComponents([.month, .day], from: .now)
        guard c.month == 9, let d = c.day else { return nil }
        // After maghrib the night of the next day begins.
        let maghrib = location.times().time(.maghrib)
        return Date.now >= maghrib ? min(30, d + 1) : d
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
        let years = Set(app.index.fardYears.compactMap(\.year)).count
        let prayers = app.index.fardYears.reduce(0) { $0 + $1.tracks.count }
        return "\(ArabicText.count(prayers, .prayer)) · \(ArabicText.count(years, .year))"
    }

    private var ramadanDetail: String {
        let years = Set(app.index.ramadanYears.compactMap(\.year)).count
        let nights = app.index.ramadanYears.reduce(0) { $0 + $1.nightCount }
        return "\(ArabicText.count(nights, .night)) · \(ArabicText.count(years, .year))"
    }

    private var mushafDetail: String {
        "\(ArabicText.count(app.index.collections(.mushaf).count, .mushaf)) من رمضان"
    }

    private var releasesDetail: String {
        let r = app.index.releases
        let years = r.compactMap(\.year)
        let span = years.min().map { lo in "من \(ArabicText.digits(lo)) إلى \(ArabicText.digits(years.max() ?? lo))هـ" }
        return [ArabicText.count(r.count, .recitation), span].compactMap { $0 }.joined(separator: " · ")
    }
}

// MARK: - Header

/// `header.top`: the round logo and «نَبَأٌ عَظِيم» in bronze Amiri, the moon button,
/// and the search field under them, on frosted pearl with a gold hairline.
private struct SiteHeader: View {
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var scheme
    @AppStorage("appearance") private var appearance: Appearance = .system

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                SiteLogo(size: 52)
                Text("نَبَأٌ عَظِيم")
                    .font(.display(30, relativeTo: .largeTitle))
                    .foregroundStyle(Theme.bronze)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button {
                    withAnimation { appearance = scheme == .dark ? .light : .dark }
                } label: {
                    Image(systemName: scheme == .dark ? "sun.max" : "moon")
                        .font(.system(size: 19))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(scheme == .dark ? "الوضع الفاتح" : "الوضع الليلي")
            }
            Button { app.isShowingSearch = true } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.accent)
                    Text("ابحث باسم السورة أو السنة").font(.ui(.subheadline)).foregroundStyle(Theme.muted)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(Theme.surface, in: .capsule)
                .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("بحث")
        }
        .padding(.horizontal, Theme.horizontalMargin)
        .padding(.top, 4)
        .padding(.bottom, 10)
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
}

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

/// `.hero`: the portrait in the gold mihrab arch with «وَرَتِّلِ الْقُرْآنَ تَرْتِيلًا»,
/// then the sheikh's name in gold and one line about the recitations.
private struct Hero: View {
    var body: some View {
        VStack(spacing: 18) {
            PortraitArch()
                .padding(.top, 30)
            VStack(spacing: 6) {
                Text("فضيلة الشيخ ناصر القطامي")
                    .font(.display(30, relativeTo: .largeTitle))
                    .goldFill()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Text("تلاوات مرتّلة للشيخ ناصر القطامي عبر السنين: ليالي رمضان ليلةً ليلة، وصلوات الفجر والمغرب والعشاء.")
                    .font(.ui(.callout))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
            OrnamentDivider()
        }
        .frame(maxWidth: .infinity)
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

// MARK: - Doors

/// `.door.ph`: a photo inside an arch, sepia, a dark fade, and the section in pearl type.
private struct PhotoDoor: View {
    let kicker: String
    let title: String
    let meta: String
    let image: String
    let focus: UnitPoint
    let route: Route

    private var doorFade: LinearGradient {
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: Theme.rgb(0x241706, 0.95), location: 0),
            Gradient.Stop(color: Theme.rgb(0x241706, 0.66), location: 0.38),
            Gradient.Stop(color: Theme.rgb(0x241706, 0.12), location: 0.72),
            Gradient.Stop(color: Theme.rgb(0xB8923F, 0.16), location: 1),
        ]
        return LinearGradient(stops: stops, startPoint: .bottom, endPoint: .top)
    }

    /// Which side of the photo stays in view (the site's `background-position`).
    private var focusAlignment: Alignment {
        focus.x < 0.4 ? .leading : focus.x > 0.6 ? .trailing : .center
    }

    var body: some View {
        NavigationLink(value: route) {
            ZStack(alignment: .bottom) {
                GeometryReader { geo in
                    Image(image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height, alignment: focusAlignment)
                        .clipped()
                        .colorMultiply(Theme.rgb(0xF2DFC0))
                        .saturation(0.8)
                        .contrast(1.06)
                }
                doorFade
                VStack(spacing: 2) {
                    Text(kicker)
                        .font(.ui(.caption2, .semibold))
                        .foregroundStyle(Theme.rgb(0xEAD9A8))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    Text(title)
                        .font(.display(19, relativeTo: .headline))
                        .foregroundStyle(Theme.rgb(0xFBF3DC))
                        .shadow(color: .black.opacity(0.45), radius: 6, y: 2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Rectangle().fill(Theme.rgb(0xE2C26F, 0.45)).frame(height: 1).padding(.horizontal, 12).padding(.vertical, 3)
                    Text(meta)
                        .font(.ui(.caption2))
                        .foregroundStyle(Theme.rgb(0xEAD9A8, 0.8))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    GoPill().padding(.top, 6)
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 14)
            }
            .aspectRatio(3 / 4.6, contentMode: .fit)
            .clipShape(ArchShape(topRadius: 90, bottomRadius: 14))
            .overlay(ArchShape(topRadius: 90, bottomRadius: 14).stroke(Theme.gold, lineWidth: 1.5))
            .overlay(alignment: .top) { DoorGem().padding(.top, 11) }
            .shadow(color: Theme.rgb(0x241706, 0.3), radius: 14, y: 12)
        }
        .buttonStyle(PressableStyle())
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)، \(meta)")
        .accessibilityAddTraits(.isButton)
    }
}

/// `.door`: a pale-gold arch with a faint inner arch, the section name in gold type.
private struct ArchDoor: View {
    let kicker: String
    let title: String
    let meta: String
    let route: Route

    var body: some View {
        NavigationLink(value: route) {
            VStack(spacing: 2) {
                Text(kicker).font(.ui(.caption2, .semibold)).foregroundStyle(Theme.muted).lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(title).font(.display(22, relativeTo: .title3)).goldFill().lineLimit(1)
                Rectangle().fill(Theme.lineStrong.opacity(0.4)).frame(height: 1).padding(.horizontal, 14).padding(.vertical, 3)
                Text(meta).font(.ui(.caption2)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.7)
                GoPill().padding(.top, 6)
            }
            .padding(.horizontal, 8)
            .padding(.top, 38)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity)
            .background {
                ZStack {
                    ArchShape(topRadius: 90, bottomRadius: 14).fill(Theme.goldSoft)
                    ArchShape(topRadius: 90, bottomRadius: 14)
                        .fill(RadialGradient(colors: [Theme.rgb(0xE3C36A, 0.26), .clear], center: .top, startRadius: 0, endRadius: 140))
                }
            }
            .overlay(ArchShape(topRadius: 90, bottomRadius: 14).stroke(Theme.lineStrong, lineWidth: 1))
            .overlay(ArchShape(topRadius: 85, bottomRadius: 10).inset(by: 5).stroke(Theme.lineStrong.opacity(0.45), lineWidth: 1))
            .overlay(alignment: .top) { DoorGem().padding(.top, 11) }
            .shadow(color: Theme.rgb(0x6E4F14, 0.12), radius: 15, y: 14)
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)، \(meta)")
        .accessibilityAddTraits(.isButton)
    }
}

/// The small glowing lozenge at the top of every door.
private struct DoorGem: View {
    var body: some View {
        Diamond(size: 7)
            .background(Circle().fill(Theme.surface.opacity(0.75)).frame(width: 14, height: 14))
            .shadow(color: Theme.rgb(0xD9B45E, 0.55), radius: 6)
    }
}

/// «استمع ‹» in a small gold capsule.
private struct GoPill: View {
    var body: some View {
        Text("استمع ‹")
            .font(.ui(.caption2, .bold))
            .foregroundStyle(Theme.onGold)
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(Theme.gold, in: .capsule)
            .shadow(color: Theme.rgb(0x6E4F14, 0.28), radius: 5, y: 4)
    }
}

// MARK: - Resume, tonight, today

/// `.resume`: «تابع من حيث توقفت» on pale gold, with the gold play button.
private struct ResumeCard: View {
    let record: ListeningRecord
    let ref: TrackRef
    @Environment(PlayerService.self) private var player

    var body: some View {
        Button { player.play(ref) } label: {
            HStack(spacing: 14) {
                Image(systemName: "play.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Theme.rgb(0x2B1F0E))
                    .frame(width: 48, height: 48)
                    .background(Theme.brightGold, in: .circle)
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 5)
                VStack(alignment: .leading, spacing: 0) {
                    Text("تابع من حيث توقفت · \(ArabicText.remaining(seconds: Int(record.remaining)))")
                        .font(.ui(.caption)).foregroundStyle(Theme.muted)
                    Text(title).font(.display(19, relativeTo: .headline)).foregroundStyle(Theme.ink).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .softBox()
            .shadow(color: Theme.rgb(0x6E4F14, 0.08), radius: 15, y: 10)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("تابع \(title)")
    }

    private var title: String {
        [ref.track.night.map { "الليلة \(ArabicText.digits($0))" } ?? ref.track.title,
         ref.year.map { "\(ref.collection.kind == .ramadan ? "رمضان " : "")\(ArabicText.digits($0))" }]
            .compactMap { $0 }.joined(separator: " · ")
    }
}

/// `.tonight`: in Ramadan, tonight's night across the years as dark arched cards.
private struct TonightRail: View {
    let night: Int
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player

    var body: some View {
        let refs = app.index.night(night).sorted { ($0.year ?? 0) > ($1.year ?? 0) }
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                SectionHeader(title: "الليلة \(ArabicText.digits(night)) من رمضان")
                Button {
                    if let f = refs.first { player.play(f, queue: refs, resume: false) }
                } label: { Label("تشغيل الكل", systemImage: "play.fill") }
                .buttonStyle(GoldButtonStyle())
            }
            Text("تلاوات الشيخ في هذه الليلة عبر السنين، جنب بعض.")
                .font(.ui(.caption)).foregroundStyle(Theme.muted)
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(refs) { ref in
                        let on = player.current?.track.id == ref.track.id
                        Button { player.play(ref, queue: refs, resume: false) } label: {
                            VStack(spacing: 2) {
                                Text(ref.year.map(ArabicText.digits) ?? "—")
                                    .font(.display(32, relativeTo: .title))
                                    .foregroundStyle(Theme.paleGoldText)
                                Text(ref.track.subtitle ?? ref.track.title)
                                    .font(.ui(.caption2))
                                    .foregroundStyle(Theme.rgb(0xD9C79C))
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .frame(minHeight: 32, alignment: .top)
                                Text(ArabicText.shortDuration(seconds: ref.track.duration))
                                    .font(.ui(.caption2)).foregroundStyle(Theme.rgb(0xA8946A))
                                Image(systemName: on && player.isPlaying ? "pause.fill" : "play.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(Theme.rgb(0x1A1209))
                                    .frame(width: 42, height: 42)
                                    .background(Theme.gold, in: .circle)
                                    .shadow(color: .black.opacity(0.35), radius: 7, y: 6)
                                    .padding(.top, 8)
                            }
                            .padding(.horizontal, 12)
                            .padding(.top, 30)
                            .padding(.bottom, 14)
                            .frame(width: 148)
                            .background {
                                ZStack {
                                    ArchShape(topRadius: 80, bottomRadius: 18)
                                        .fill(LinearGradient(colors: [Theme.rgb(0x2E2110), Theme.rgb(0x1A130B)], startPoint: .top, endPoint: .bottom))
                                    ArchShape(topRadius: 80, bottomRadius: 18)
                                        .fill(RadialGradient(colors: [Theme.rgb(0xE3C36A, 0.22), .clear], center: .top, startRadius: 0, endRadius: 110))
                                }
                            }
                            .overlay(ArchShape(topRadius: 80, bottomRadius: 18)
                                .stroke(on ? Theme.rgb(0xE3C36A) : Theme.rgb(0x8F6A22), lineWidth: on ? 2 : 1))
                            .shadow(color: Theme.rgb(0x1E1408, 0.6), radius: 14, y: 14)
                        }
                        .buttonStyle(PressableStyle())
                        .trackMenu(ref)
                    }
                }
                .padding(.horizontal, Theme.horizontalMargin)
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Theme.horizontalMargin)
        }
    }
}

/// «مواقيت اليوم»: six tiles, the current prayer in gold, as the site's prayer panel.
private struct PrayerPanel: View {
    @Environment(LocationStore.self) private var location

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { ctx in
            let times = location.times(on: ctx.date)
            let next = times.next(after: ctx.date)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Diamond(size: 7)
                    Text("مواقيت اليوم").font(.display(22, relativeTo: .title3)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(location.coordinate.name).font(.ui(.caption, .medium)).foregroundStyle(Theme.muted)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                    ForEach(PrayerTimes.Prayer.allCases, id: \.self) { p in
                        let on = p == next
                        VStack(spacing: 0) {
                            Text(p.arabic).font(.ui(.caption, .medium))
                                .foregroundStyle(on ? Theme.rgb(0xFFF3D2) : Theme.muted)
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
            }
            .panelBox()
        }
    }
}

/// «الجديد»: recordings added since the app was last opened.
private struct NewSection: View {
    let refs: [TrackRef]
    @Environment(PlayerService.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "الجديد منذ آخر زيارة", trailing: ArabicText.count(refs.count, .recitation))
            ForEach(refs.prefix(5)) { ref in
                Button { player.play(ref, queue: refs) } label: {
                    TrackRow(ref: ref, detail: ref.collection.title)
                }
                .buttonStyle(PressableStyle())
                .trackMenu(ref)
            }
        }
    }
}

/// «مقترح لهذا الوقت»: changes with the time of day, Fridays and Ramadan nights.
private struct SuggestionsSection: View {
    let moment: ListeningMoment
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player

    var body: some View {
        let s = SuggestionEngine.suggest(for: moment, in: app.index)
        if !s.items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "مقترح لهذا الوقت", trailing: s.label)
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(Array(s.items.enumerated()), id: \.element.id) { i, item in
                            Button {
                                player.play(item.ref, queue: s.items.map(\.ref), resume: false)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.reason)
                                        .font(.ui(.caption2, .semibold))
                                        .foregroundStyle(i == 0 ? Theme.onGold : Theme.accent)
                                        .padding(.horizontal, 9).padding(.vertical, 1)
                                        .background {
                                            if i == 0 { Capsule().fill(Theme.gold) } else { Capsule().fill(Theme.brassSoft) }
                                        }
                                    Text(item.title)
                                        .font(.display(19, relativeTo: .title3))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                    Text(item.detail).font(.ui(.caption)).foregroundStyle(Theme.muted)
                                }
                                .frame(width: 150, height: 116, alignment: .topLeading)
                                .cardBox(cornerRadius: 18, padding: 14)
                            }
                            .buttonStyle(PressableStyle())
                            .trackMenu(item.ref)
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
}

/// «نفحات»: today's clip as a night card with the verse in the Mushaf font.
private struct NafahatSection: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if let n = app.nafhaOfTheDay {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(title: "نفحة اليوم", trailing: ArabicText.count(app.nafahat.count, .track))
                Button { app.isShowingNafahat = true } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(n.ayat.first?.text ?? "")
                            .font(.quran(22))
                            .lineSpacing(8)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(Theme.rgb(0xF6E6B8))
                        HStack {
                            Text("\(n.surah) \(n.range) · \(n.source)")
                                .font(.ui(.caption))
                                .foregroundStyle(Theme.rgb(0xCDB27A))
                            Spacer()
                            Text("شاهد النفحات ‹").font(.ui(.caption, .bold)).foregroundStyle(Theme.rgb(0x1A1209))
                                .padding(.horizontal, 12).padding(.vertical, 4)
                                .background(Theme.brightGold, in: .capsule)
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(colors: [Theme.rgb(0x2E2110), Theme.rgb(0x1A130B)], startPoint: .top, endPoint: .bottom),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Theme.rgb(0x8F6A22), lineWidth: 1))
                    .shadow(color: Theme.rgb(0x1E1408, 0.5), radius: 14, y: 12)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("نفحة اليوم: \(n.surah) \(n.range)")
            }
        }
    }
}

/// `footer`: the name in Amiri and the sources, centred.
private struct SiteFooter: View {
    var body: some View {
        VStack(spacing: 8) {
            OrnamentDivider()
            Text("نَبَأٌ عَظِيم").font(.display(24, relativeTo: .title2)).goldFill()
            Text("تلاوات الشيخ ناصر القطامي عبر السنين. التسجيلات مستضافة لدى مصادرها.")
                .font(.ui(.caption)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
    }
}
