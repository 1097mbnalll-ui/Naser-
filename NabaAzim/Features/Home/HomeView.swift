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
                        ResumeCard(record: last.record, ref: last.ref)
                    }
                    TimelineView(.periodic(from: .now, by: 300)) { context in
                        SuggestionsSection(moment: ListeningMoment(date: context.date))
                    }
                    VStack(spacing: 12) {
                        SectionCard(title: "الفروض", detail: fardDetail, image: "DoorFard", route: .allCollections(.fard))
                        SectionCard(title: "التراويح", detail: ramadanDetail, image: "DoorRamadan", route: .allCollections(.ramadan))
                        SectionCard(title: "الإصدارات", detail: releasesDetail, image: nil, route: .releases)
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

/// The sheikh's photo in the middle, his name, and what the library holds.
private struct ProfileHeader: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(spacing: 8) {
            Image("Portrait")
                .resizable()
                .scaledToFill()
                .frame(width: 104, height: 104, alignment: .top)
                .clipShape(.circle)
                .padding(3)
                .overlay(Circle().strokeBorder(Theme.tint, lineWidth: 1.5))
                .accessibilityHidden(true)
            Text("الشيخ ناصر القطامي")
                .font(.title3.bold())
            if let years = app.index.yearRange {
                Text("\(ArabicText.count(app.index.trackCount, .recitation)) · من \(ArabicText.digits(years.lowerBound)) إلى \(ArabicText.digits(years.upperBound))هـ")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .accessibilityElement(children: .combine)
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
private struct SectionCard: View {
    let title: String
    let detail: String
    let image: String?
    let route: Route

    var body: some View {
        NavigationLink(value: route) {
            ZStack(alignment: .bottom) {
                if let image {
                    Image(image)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 136)
                        .clipped()
                    LinearGradient(colors: [.black.opacity(0.75), .black.opacity(0.1)], startPoint: .bottom, endPoint: .top)
                } else {
                    Theme.cover
                }
                HStack(alignment: .lastTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.naskh(34, relativeTo: .largeTitle))
                        Text(detail).font(.subheadline).opacity(0.85)
                    }
                    Spacer()
                    Image(systemName: "chevron.forward")
                        .font(.headline)
                        .opacity(0.7)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(image == nil ? AnyShapeStyle(Theme.tint) : AnyShapeStyle(.white))
                .padding(20)
            }
            .frame(height: 136)
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)، \(detail)")
        .accessibilityAddTraits(.isButton)
    }
}
