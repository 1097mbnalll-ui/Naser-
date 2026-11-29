import NabaKit
import SwiftData
import SwiftUI

/// «استمع»: the sheikh's photo, then «أكمل», then what suits this moment,
/// then الفروض، التراويح and الإصدارات. One play button is the only icon in the content.
struct HomeView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Query(sort: \ListeningRecord.updatedAt, order: .reverse) private var records: [ListeningRecord]

    var body: some View {
        @Bindable var app = app
        NavigationStack(path: $app.homePath) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                    ProfileHeader()
                    if player.current == nil, let last = lastUnfinished {
                        ResumeRow(record: last.record, ref: last.ref)
                    }
                    VStack(spacing: 14) {
                        BigButton(title: "تلاوات الفروض", detail: fardDetail, route: .allCollections(.fard))
                        BigButton(title: "تلاوات التراويح", detail: ramadanDetail, route: .allCollections(.ramadan))
                        BigButton(title: "المصحف المرتّل", detail: mushafDetail, route: .allCollections(.mushaf))
                        BigButton(title: "الإصدارات", detail: releasesDetail, route: .releases)
                    }
                    TimelineView(.periodic(from: .now, by: 300)) { context in
                        SuggestionsSection(moment: ListeningMoment(date: context.date))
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
            .background(Theme.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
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

/// The sheikh's photo, then his name large in Naskh, like a title page.
private struct ProfileHeader: View {
    var body: some View {
        VStack(spacing: 6) {
            Image("Portrait")
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64, alignment: .top)
                .clipShape(.circle)
                .padding(3)
                .overlay(Circle().strokeBorder(Theme.tint, lineWidth: 1.5))
                .accessibilityHidden(true)
            Text("تلاوات فضيلة الشيخ")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .padding(.top, 4)
            Text("ناصر القطامي")
                .font(.naskh(44, relativeTo: .largeTitle))
                .foregroundStyle(Theme.tint)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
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

/// «أكمل من حيث توقفت»: the one strong, tinted element on the screen.
private struct ResumeCard: View {
    let record: ListeningRecord
    let ref: TrackRef
    @Environment(PlayerService.self) private var player

    var body: some View {
        Button {
            player.play(ref)
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("أكمل من حيث توقفت").font(.footnote.weight(.medium)).opacity(0.85)
                    Text(title).font(.headline)
                    Text(subtitle).font(.subheadline).opacity(0.85)
                    ProgressView(value: record.progress)
                        .tint(.white)
                        .padding(.top, 6)
                }
                Spacer(minLength: 8)
                Image(systemName: "play.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.tint)
                    .frame(width: 56, height: 56)
                    .background(.white, in: .circle)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(18)
            .background(Theme.tint, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("أكمل \(title)، \(subtitle)")
    }

    private var title: String {
        [ref.track.title, ref.year.map { "\(ref.collection.kind == .ramadan ? "رمضان " : "")\(ArabicText.digits($0))" }]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private var subtitle: String {
        let chapter = ref.track.chapterIndex(at: record.position).flatMap { ref.track.chapters?[$0].title }
        return [chapter.map { "سورة \($0)" }, ArabicText.remaining(seconds: Int(record.remaining))]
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

/// «الإصدارات»: square typographic covers with the album name.
private struct ReleasesSection: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player

    var body: some View {
        let releases = app.index.releases
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "الإصدارات", link: "الكل", route: .allCollections(.release))
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(Array(releases.enumerated()), id: \.element.id) { i, ref in
                        Button { player.play(ref, queue: releases) } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(ref.track.title)
                                    .font(.naskh(19, relativeTo: .title3))
                                    .foregroundStyle(i % 3 == 0 ? Theme.tint : .primary)
                                    .multilineTextAlignment(.leading)
                                    .lineLimit(3)
                                    .padding(14)
                                    .frame(width: 140, height: 140, alignment: .bottomLeading)
                                    .background(i % 3 == 0 ? Theme.cover : Theme.fill,
                                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                Text([ref.year.map { ArabicText.digits($0) + "هـ" }, ArabicText.shortDuration(seconds: ref.track.duration)]
                                        .compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption)
                                    .foregroundStyle(Theme.secondaryText)
                            }
                        }
                        .buttonStyle(.plain)
                        .trackMenu(ref)
                    }
                }
                .padding(.horizontal, Theme.horizontalMargin)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -Theme.horizontalMargin)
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

/// A full-width rectangle that opens one part of the library: الفروض، التراويح، الإصدارات.
/// Calm two-colour gradients instead of photos: dawn for the prayers, night for Ramadan, gold for releases.
private struct SectionCard: View {
    let title: String
    let detail: String
    let colors: [Color]
    let route: Route

    static let dawn = [Color(red: 0.80, green: 0.53, blue: 0.38), Color(red: 0.33, green: 0.45, blue: 0.60)]
    static let night = [Color(red: 0.16, green: 0.22, blue: 0.38), Color(red: 0.05, green: 0.08, blue: 0.16)]
    static let gold = [Color(red: 0.74, green: 0.56, blue: 0.27), Color(red: 0.42, green: 0.30, blue: 0.13)]

    var body: some View {
        NavigationLink(value: route) {
            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.naskh(32, relativeTo: .largeTitle))
                    Text(detail).font(.subheadline).opacity(0.85)
                }
                Spacer()
                Image(systemName: "chevron.forward")
                    .font(.headline)
                    .opacity(0.7)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.white)
            .padding(20)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .bottom)
            .background(
                LinearGradient(colors: colors, startPoint: .topTrailing, endPoint: .bottomLeading),
                in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)، \(detail)")
        .accessibilityAddTraits(.isButton)
    }
}

/// One of the big, centred buttons on the home screen. All four share one colour,
/// so the screen reads as a single calm menu.
private struct BigButton: View {
    let title: String
    let detail: String
    let route: Route
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NavigationLink(value: route) {
            VStack(spacing: 2) {
                Text(title).font(.naskh(28, relativeTo: .title))
                Text(detail).font(.footnote).opacity(0.75)
            }
            .foregroundStyle(scheme == .dark ? Color(red: 0.91, green: 0.79, blue: 0.54) : Color(red: 0.96, green: 0.91, blue: 0.78))
            .frame(maxWidth: .infinity, minHeight: 92)
            .background(
                LinearGradient(colors: scheme == .dark
                               ? [Color(red: 0.23, green: 0.17, blue: 0.09), Color(red: 0.13, green: 0.10, blue: 0.05)]
                               : [Color(red: 0.55, green: 0.39, blue: 0.15), Color(red: 0.37, green: 0.25, blue: 0.10)],
                               startPoint: .topTrailing, endPoint: .bottomLeading),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color(red: 0.91, green: 0.79, blue: 0.54).opacity(0.2), lineWidth: 1)
            )
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)، \(detail)")
        .accessibilityAddTraits(.isButton)
    }
}
