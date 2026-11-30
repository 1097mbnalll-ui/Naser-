import NabaKit
import SwiftUI

/// A year: «التراويح ١٤٤٤هـ» with its nights, or «الفروض ١٤٤٤هـ» grouped by Hijri month.
struct CollectionView: View {
    let collection: CatalogCollection

    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads
    @AppStorage("allowCellularDownloads") private var allowCellular = true
    @State private var prayer = "الكل"

    private var refs: [TrackRef] { collection.tracks.map { TrackRef(track: $0, collection: collection) } }

    private var visible: [TrackRef] {
        prayer == "الكل" ? refs : refs.filter { $0.track.prayer == prayer }
    }

    var body: some View {
        List {
            Section {
                header
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            switch collection.kind {
            case .ramadan: nights
            case .fard: prayersByMonth
            default: plain
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var navTitle: String {
        collection.year.map { "\(kindName) \(ArabicText.digits($0))" } ?? collection.title
    }

    private var kindName: String {
        switch collection.kind {
        case .ramadan: "التراويح"
        case .fard: "الفروض"
        case .release: "الإصدارات"
        case .mushaf: "مصحف رمضان"
        case .misc: "تسجيلات"
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(collection.kind == .fard ? collection.title.components(separatedBy: " ").first ?? kindName : kindName)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.secondaryText)
            if let y = collection.year {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(ArabicText.digits(y)).font(.naskh(56, relativeTo: .largeTitle))
                    Text("هـ").font(.naskh(24, relativeTo: .title)).foregroundStyle(Theme.secondaryText)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("عام \(y) هجري")
            } else {
                Text(collection.title).font(.naskh(34, relativeTo: .largeTitle))
            }
            Text(summary).font(.subheadline).foregroundStyle(Theme.secondaryText)
            HStack(spacing: 10) {
                Button {
                    if let first = visible.first { player.play(first, queue: visible, resume: false) }
                } label: {
                    Label("تشغيل", systemImage: "play.fill").font(.headline).padding(.horizontal, 10)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                Button {
                    let shuffled = visible.shuffled()
                    if let first = shuffled.first { player.play(first, queue: shuffled, resume: false) }
                } label: {
                    Text("عشوائي").font(.headline).padding(.horizontal, 10)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
            }
            .padding(.top, 10)
            saveYear
            if collection.kind == .fard {
                Picker("الصلاة", selection: $prayer) {
                    ForEach(["الكل", "الفجر", "المغرب", "العشاء"], id: \.self) { Text($0 == "الكل" ? $0 : String($0.dropFirst(2))) }
                }
                .pickerStyle(.segmented)
                .padding(.top, 14)
            }
        }
        .padding(.vertical, 8)
    }

    /// «حفظ العام»: downloads every recording of this year for listening without internet.
    @ViewBuilder private var saveYear: some View {
        let ids = collection.tracks.filter { !$0.isYouTube }.map(\.id)
        let saved = ids.filter { downloads.downloaded.contains($0) }.count
        let inProgress = ids.filter { downloads.isDownloading($0) }.count
        Group {
            if ids.isEmpty {
                Text("تُشغَّل من يوتيوب، ولا تُحفظ للاستماع بدون إنترنت")
            } else if saved == ids.count {
                Text("محفوظ كاملًا للاستماع بدون إنترنت")
            } else if inProgress > 0 {
                Button("يُنزَّل \(ArabicText.digits(saved)) من \(ArabicText.digits(ids.count)) · إيقاف") {
                    ids.forEach { downloads.cancel($0) }
                }
            } else {
                Button(saved > 0 ? "أكمل حفظ العام (\(ArabicText.digits(saved)) من \(ArabicText.digits(ids.count)))"
                                 : "حفظ العام للاستماع بدون إنترنت") {
                    collection.tracks.forEach { downloads.download($0, allowCellular: allowCellular) }
                }
            }
        }
        .font(.subheadline.weight(.medium))
        .foregroundStyle(Theme.tint)
        .buttonStyle(.plain)
        .frame(minHeight: 44)
    }

    private var summary: String {
        let hours = ArabicText.shortDuration(seconds: collection.totalSeconds)
        switch collection.kind {
        case .ramadan: return "\(ArabicText.count(collection.nightCount, .night)) · \(hours)"
        case .fard: return "\(ArabicText.count(collection.tracks.count, .prayer)) · \(hours)"
        default: return "\(ArabicText.count(collection.tracks.count, .recitation)) · \(hours)"
        }
    }

    // Ramadan: one row per recording; the night number only on the first part.
    @ViewBuilder private var nights: some View {
        let sorted = refs.sorted { ($0.track.night ?? 99, $0.track.id) < ($1.track.night ?? 99, $1.track.id) }
        ForEach(Array(sorted.enumerated()), id: \.element.id) { i, ref in
            let sameNightAsPrevious = i > 0 && sorted[i - 1].track.night == ref.track.night
            row(ref, number: sameNightAsPrevious ? " " : ref.track.night.map(ArabicText.digits) ?? "",
                title: ref.track.subtitle ?? ref.track.title,
                detail: ref.track.part, queue: sorted, moon: sameNightAsPrevious ? nil : ref.track.night)
        }
    }

    // Fard: sections by Hijri month, newest first.
    @ViewBuilder private var prayersByMonth: some View {
        let dated = visible.filter { $0.track.hijriMonth != nil }
        let months = Array(Set(dated.compactMap(\.track.hijriMonth))).sorted(by: >)
        ForEach(months, id: \.self) { m in
            let items = dated.filter { $0.track.hijriMonth == m }
                .sorted { ($0.track.hijriDay ?? 0) > ($1.track.hijriDay ?? 0) }
            Section(ArabicText.hijriMonths[m - 1]) {
                ForEach(items) { ref in
                    row(ref, number: ref.track.hijriDay.map(ArabicText.digits) ?? "", title: nil,
                        detail: ref.track.subtitle, queue: items)
                }
            }
        }
        let undated = visible.filter { $0.track.hijriMonth == nil }
        if !undated.isEmpty {
            Section(dated.isEmpty ? "" : "بلا تاريخ") {
                ForEach(undated) { ref in row(ref, number: nil, title: nil, detail: ref.track.subtitle, queue: undated) }
            }
        }
    }

    @ViewBuilder private var plain: some View {
        ForEach(refs) { ref in row(ref, number: nil, title: nil, detail: ref.track.subtitle, queue: refs) }
    }

    private func row(_ ref: TrackRef, number: String?, title: String?, detail: String?, queue: [TrackRef], moon: Int? = nil) -> some View {
        Button { player.play(ref, queue: queue) } label: {
            TrackRow(ref: ref, number: number, title: title, detail: detail, moon: moon)
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .trackMenu(ref)
    }
}

/// «الكل»: every year of one kind.
struct AllCollectionsView: View {
    let kind: CatalogCollection.Kind
    @Environment(AppModel.self) private var app

    var body: some View {
        let items = kind == .ramadan ? app.index.ramadanYears : app.index.collections(kind)
        List(items) { c in
            NavigationLink(value: Route.collection(c)) {
                HStack(spacing: 16) {
                    Text(c.year.map(ArabicText.digits) ?? "")
                        .font(.naskh(28, relativeTo: .title))
                        .frame(minWidth: 70, alignment: .leading)
                    VStack(alignment: .leading) {
                        Text(c.title).font(.body)
                        Text(caption(c)).font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                }
                .padding(.vertical, 6)
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(kind == .ramadan ? "التراويح" : kind == .fard ? "الفروض" : kind == .mushaf ? "المصحف المرتّل" : "الإصدارات")
    }

    private func caption(_ c: CatalogCollection) -> String {
        switch kind {
        case .ramadan: ArabicText.count(c.nightCount, .night)
        case .fard: ArabicText.count(c.tracks.count, .prayer)
        case .mushaf: ArabicText.count(c.tracks.count, .surah)
        default: ArabicText.count(c.tracks.count, .recitation)
        }
    }
}

/// «الإصدارات»: every album, newest year first, grouped by year.
struct ReleasesListView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player

    var body: some View {
        let releases = app.index.releases
        let years = Array(Set(releases.compactMap(\.year))).sorted(by: >)
        List {
            ForEach(years, id: \.self) { y in
                let items = releases.filter { $0.year == y }
                Section {
                    ForEach(items) { ref in
                        Button { player.play(ref, queue: releases) } label: {
                            TrackRow(ref: ref, detail: ref.collection.title)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .trackMenu(ref)
                    }
                } header: {
                    Text(ArabicText.digits(y) + "هـ").font(.naskh(24, relativeTo: .title2)).foregroundStyle(.primary)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("الإصدارات")
    }
}
