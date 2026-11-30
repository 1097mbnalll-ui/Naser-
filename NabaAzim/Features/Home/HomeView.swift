import NabaKit
import SwiftData
import SwiftUI

/// «استمع»: the sheikh's photo, then «أكمل», then what suits this moment,
/// then الفروض، التراويح and الإصدارات. One play button is the only icon in the content.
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
                    VStack(alignment: .leading, spacing: 14) {
                        ProfileHeader()
                        if player.current == nil, let last = lastUnfinished {
                            ResumeRow(record: last.record, ref: last.ref)
                        }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                            IconTile(title: "الفروض", detail: fardDetail, symbol: "sunrise.fill", route: .allCollections(.fard))
                            IconTile(title: "التراويح", detail: ramadanDetail, symbol: "moon.stars.fill", route: .allCollections(.ramadan))
                            IconTile(title: "المصحف", detail: mushafDetail, symbol: "book.fill", route: .allCollections(.mushaf))
                            IconTile(title: "الإصدارات", detail: releasesDetail, symbol: "opticaldisc.fill", route: .releases)
                        }
                    }
                    TodayPanel()
                    if !newRefs.isEmpty { NewSection(refs: newRefs) }
                    TimelineView(.periodic(from: .now, by: 300)) { context in
                        SuggestionsSection(moment: ListeningMoment(date: context.date, prayers: location.times(on: context.date)))
                    }
                    NafahatSection()
                    NavigationLink(value: Route.surahs) {
                        Text("تصفّح حسب السورة")
                            .font(.body.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                }
                .padding(.horizontal, Theme.horizontalMargin)
                .padding(.bottom, 24)
            }
            .background(alignment: .top) {
                // A soft gold light behind the name; the rest of the page stays calm.
                RadialGradient(colors: [Theme.tint.opacity(0.16), .clear], center: .topTrailing, startRadius: 10, endRadius: 360)
                    .frame(height: 360)
                    .ignoresSafeArea()
            }
            .background(Theme.background)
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

    private var fardDetail: String {
        let years = Set(app.index.fardYears.compactMap(\.year)).count
        let prayers = app.index.fardYears.reduce(0) { $0 + $1.tracks.count }
        return "\(ArabicText.count(years, .year)) · \(ArabicText.count(prayers, .prayer))"
    }

    private var ramadanDetail: String {
        let years = Set(app.index.ramadanYears.compactMap(\.year)).count
        let nights = app.index.ramadanYears.reduce(0) { $0 + $1.nightCount }
        return "\(ArabicText.count(years, .year)) · \(ArabicText.count(nights, .night))"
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

    /// «١٣٥ صلاة», or «فجريات · ٦ صلوات» when a year has more than one upload.
    private func fardCaption(_ c: CatalogCollection) -> String {
        let count = ArabicText.count(c.tracks.count, .prayer)
        let first = c.title.split(separator: " ").first.map(String.init) ?? ""
        return first == "فروض" ? count : "\(first) · \(count)"
    }
}

/// The sheikh's photo beside his name in gold Ruqaa script.
private struct ProfileHeader: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 14) {
            Image("Portrait")
                .resizable()
                .scaledToFill()
                .frame(width: 60, height: 60, alignment: .top)
                .clipShape(.circle)
                .padding(3)
                .overlay(Circle().strokeBorder(Theme.tint, lineWidth: 1.5))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text("تلاوات فضيلة الشيخ")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                Text("ناصر القطامي")
                    .font(.custom("ArefRuqaa-Bold", size: 40, relativeTo: .largeTitle))
                    .foregroundStyle(LinearGradient(
                        colors: scheme == .dark
                            ? [Color(red: 0.95, green: 0.87, blue: 0.65), Color(red: 0.78, green: 0.60, blue: 0.30)]
                            : [Color(red: 0.85, green: 0.69, blue: 0.42), Color(red: 0.60, green: 0.42, blue: 0.13)],
                        startPoint: .top, endPoint: .bottom))
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// One of the four large icons: a symbol for the section, its name and what it holds.
private struct IconTile: View {
    let title: String
    let detail: String
    let symbol: String
    let route: Route
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NavigationLink(value: route) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: symbol)
                    .font(.system(size: 30, weight: .regular))
                    .symbolRenderingMode(.hierarchical)
                    .frame(height: 40)
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Text(title).font(.naskh(24, relativeTo: .title2)).lineLimit(1).minimumScaleFactor(0.8)
                Text(detail).font(.caption).opacity(0.75).lineLimit(1).minimumScaleFactor(0.8)
            }
            .foregroundStyle(scheme == .dark ? Color(red: 0.92, green: 0.80, blue: 0.55) : Color(red: 0.98, green: 0.95, blue: 0.86))
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
            .background(
                LinearGradient(colors: scheme == .dark
                               ? [Color(red: 0.23, green: 0.17, blue: 0.09), Color(red: 0.11, green: 0.09, blue: 0.05)]
                               : [Color(red: 0.64, green: 0.46, blue: 0.18), Color(red: 0.42, green: 0.29, blue: 0.11)],
                               startPoint: .topTrailing, endPoint: .bottomLeading),
                in: RoundedRectangle(cornerRadius: 26, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)، \(detail)")
        .accessibilityAddTraits(.isButton)
    }
}

/// «اليوم»: the wird ring and the next prayer, side by side.
private struct TodayPanel: View {
    @Environment(LocationStore.self) private var location

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            WirdPanel()
            Divider()
            TimelineView(.periodic(from: .now, by: 60)) { ctx in
                let times = location.times(on: ctx.date)
                let next = times.next(after: ctx.date)
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("الصلاة القادمة · \(location.coordinate.name)").font(.caption).foregroundStyle(Theme.secondaryText)
                        if let next {
                            Text("\(next.arabic) \(ArabicText.clockTime(times.time(next)))").font(.headline)
                        } else {
                            Text("الفجر غدًا").font(.headline)
                        }
                    }
                    Spacer()
                    Text(["الفجر", "الظهر", "العصر", "المغرب", "العشاء"].enumerated().map { i, n in
                        let p: PrayerTimes.Prayer = [.fajr, .dhuhr, .asr, .maghrib, .isha][i]
                        return "\(n) \(ArabicText.clockTime(times.time(p)).replacingOccurrences(of: " ص", with: "").replacingOccurrences(of: " م", with: ""))"
                    }.joined(separator: "  "))
                    .font(.caption2)
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.trailing)
                }
            }
        }
        .padding(16)
        .softBox()
    }
}

/// «الجديد»: recordings added since the app was last opened.
private struct NewSection: View {
    let refs: [TrackRef]
    @Environment(PlayerService.self) private var player

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("الجديد منذ آخر زيارة").font(.title3.bold())
                Spacer()
                Text(ArabicText.count(refs.count, .recitation)).font(.subheadline).foregroundStyle(Theme.tint)
            }
            ForEach(refs.prefix(5)) { ref in
                Button { player.play(ref, queue: refs) } label: {
                    TrackRow(ref: ref, detail: ref.collection.title)
                }
                .buttonStyle(.plain)
                .trackMenu(ref)
            }
        }
    }
}

/// «أكمل من حيث توقفت» as one compact row above the big buttons.
private struct ResumeRow: View {
    let record: ListeningRecord
    let ref: TrackRef
    @Environment(PlayerService.self) private var player

    var body: some View {
        Button { player.play(ref) } label: {
            HStack(spacing: 12) {
                Image(systemName: "play.fill")
                    .font(.headline)
                    .foregroundStyle(Theme.background)
                    .frame(width: 42, height: 42)
                    .background(Theme.tint, in: .circle)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("أكمل من حيث توقفت").font(.caption.weight(.medium)).foregroundStyle(Theme.tint)
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Text(ArabicText.remaining(seconds: Int(record.remaining)))
                    .font(.caption).foregroundStyle(Theme.secondaryText)
            }
            .padding(12)
            .softBox(cornerRadius: 20)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("أكمل \(title)")
    }

    private var title: String {
        [ref.track.title, ref.year.map { "\(ref.collection.kind == .ramadan ? "رمضان " : "")\(ArabicText.digits($0))" }]
            .compactMap { $0 }.joined(separator: " · ")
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
                HStack(alignment: .firstTextBaseline) {
                    Text("مقترح لهذا الوقت").font(.title3.bold())
                    Spacer()
                    Text(s.label).font(.subheadline.weight(.medium)).foregroundStyle(Theme.tint)
                }
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(Array(s.items.enumerated()), id: \.element.id) { i, item in
                            Button {
                                player.play(item.ref, queue: s.items.map(\.ref), resume: false)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.reason).font(.caption.weight(.medium)).foregroundStyle(Theme.tint)
                                    Text(item.title)
                                        .font(.naskh(20, relativeTo: .title3))
                                        .foregroundStyle(.primary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                    Text(item.detail).font(.caption).foregroundStyle(Theme.secondaryText)
                                }
                                .padding(14)
                                .frame(width: 156, height: 128, alignment: .topLeading)
                                .background(i == 0 ? Theme.tint.opacity(0.15) : Theme.fill,
                                            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .trackMenu(item.ref)
                        }
                    }
                    .padding(.horizontal, Theme.horizontalMargin)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -Theme.horizontalMargin)
            }
        }
    }
}


/// «نفحات»: today's clip as one quiet box; opens the full-screen clips.
private struct NafahatSection: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        if let n = app.nafhaOfTheDay {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("نفحات").font(.title3.bold())
                    Spacer()
                    Text(ArabicText.count(app.nafahat.count, .track)).font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
                Button { app.isShowingNafahat = true } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(n.ayat.first?.text ?? "")
                            .font(.quran(22))
                            .lineSpacing(8)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                            .foregroundStyle(.primary)
                        Text("\(n.surah) \(n.range) · \(n.source)")
                            .font(.caption)
                            .foregroundStyle(Theme.secondaryText)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.cover, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("نفحة اليوم: \(n.surah) \(n.range)")
            }
        }
    }
}


