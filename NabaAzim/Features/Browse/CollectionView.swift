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
            header
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: Theme.horizontalMargin, bottom: 8, trailing: Theme.horizontalMargin))
            switch collection.kind {
            case .ramadan: nights
            case .fard: prayersByMonth
            default: plain
            }
        }
        .siteList()
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .siteNavigationBar()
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
        VStack(alignment: .leading, spacing: 4) {
            Text(collection.kind == .fard ? collection.title.components(separatedBy: " ").first ?? kindName : kindName)
                .font(.ui(.footnote, .semibold))
                .foregroundStyle(Theme.accent)
            if let y = collection.year {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(ArabicText.digits(y)).font(.display(58, relativeTo: .largeTitle)).goldFill()
                    Text("هـ").font(.display(26, relativeTo: .title)).foregroundStyle(Theme.muted)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("عام \(y) هجري")
            } else {
                Text(collection.title).font(.display(36, relativeTo: .largeTitle)).goldFill()
            }
            Text(summary).font(.ui(.subheadline)).foregroundStyle(Theme.muted)
            HStack(spacing: 10) {
                Button {
                    if let first = visible.first { player.play(first, queue: visible, resume: false) }
                } label: {
                    Label("تشغيل الكل", systemImage: "play.fill")
                }
                .buttonStyle(GoldButtonStyle())
                Button {
                    let shuffled = visible.shuffled()
                    if let first = shuffled.first { player.play(first, queue: shuffled, resume: false) }
                } label: {
                    Label("عشوائي", systemImage: "shuffle")
                }
                .buttonStyle(OutlineButtonStyle())
            }
            .padding(.top, 10)
            saveYear
            if collection.kind == .fard {
                PillPicker(selection: $prayer, options: ["الكل", "الفجر", "المغرب", "العشاء"]) {
                    $0 == "الكل" ? $0 : String($0.dropFirst(2))
                }
                .padding(.top, 8)
            }
            OrnamentDivider().padding(.top, 12)
        }
        .padding(.top, 12)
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
        .font(.ui(.footnote, .semibold))
        .foregroundStyle(Theme.accent)
        .buttonStyle(.plain)
        .frame(minHeight: 40)
    }

    private var summary: String {
        let hours = ArabicText.shortDuration(seconds: collection.totalSeconds)
        switch collection.kind {
        case .ramadan: return "\(ArabicText.count(collection.nightCount, .night)) · \(hours)"
        case .fard: return "\(ArabicText.count(collection.tracks.count, .prayer)) · \(hours)"
        default: return "\(ArabicText.count(collection.tracks.count, .recitation)) · \(hours)"
        }
    }

    // Ramadan: one card per recording; the night's moon only on the first part.
    @ViewBuilder private var nights: some View {
        let sorted = refs.sorted { ($0.track.night ?? 99, $0.track.id) < ($1.track.night ?? 99, $1.track.id) }
        ForEach(Array(sorted.enumerated()), id: \.element.id) { i, ref in
            let sameNightAsPrevious = i > 0 && sorted[i - 1].track.night == ref.track.night
            row(ref, number: nil,
                title: [ref.track.night.map { "الليلة \(ArabicText.digits($0))" }, ref.track.subtitle ?? ref.track.title]
                    .compactMap { $0 }.joined(separator: " · "),
                detail: ref.track.part, queue: sorted, moon: sameNightAsPrevious ? nil : ref.track.night)
        }
    }

    // Fard: groups by Hijri month, newest first.
    @ViewBuilder private var prayersByMonth: some View {
        let dated = visible.filter { $0.track.hijriMonth != nil }
        let months = Array(Set(dated.compactMap(\.track.hijriMonth))).sorted(by: >)
        ForEach(months, id: \.self) { m in
            let items = dated.filter { $0.track.hijriMonth == m }
                .sorted { ($0.track.hijriDay ?? 0) > ($1.track.hijriDay ?? 0) }
            GroupHeader(title: ArabicText.hijriMonths[m - 1], detail: ArabicText.count(items.count, .prayer))
                .trackListRow()
            ForEach(items) { ref in
                row(ref, number: ref.track.hijriDay.map(ArabicText.digits) ?? "", title: nil,
                    detail: dayAndPrayer(ref), queue: items)
            }
        }
        let undated = visible.filter { $0.track.hijriMonth == nil }
        if !undated.isEmpty {
            if !dated.isEmpty { GroupHeader(title: "بلا تاريخ").trackListRow() }
            ForEach(undated) { ref in row(ref, number: nil, title: nil, detail: ref.track.subtitle, queue: undated) }
        }
    }

    /// «الجمعة · الفجر»: the weekday worked out from the Hijri date, then the prayer.
    private func dayAndPrayer(_ ref: TrackRef) -> String? {
        let t = ref.track
        var parts: [String] = []
        if let y = ref.year, let m = t.hijriMonth, let d = t.hijriDay,
           let w = ArabicText.weekday(year: y, month: m, day: d) { parts.append(w) }
        if let p = t.subtitle ?? t.prayer { parts.append(p) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    @ViewBuilder private var plain: some View {
        ForEach(refs) { ref in row(ref, number: nil, title: nil, detail: ref.track.subtitle, queue: refs) }
    }

    private func row(_ ref: TrackRef, number: String?, title: String?, detail: String?, queue: [TrackRef], moon: Int? = nil) -> some View {
        Button { player.play(ref, queue: queue) } label: {
            TrackRow(ref: ref, number: number, title: title, detail: detail, moon: moon)
        }
        .buttonStyle(PressableStyle())
        .trackListRow()
        .trackMenu(ref)
    }
}

/// «الكل»: every year of one kind, as the site's arched year cards.
struct AllCollectionsView: View {
    let kind: CatalogCollection.Kind
    @Environment(AppModel.self) private var app

    var body: some View {
        let items = (kind == .ramadan ? app.index.ramadanYears : app.index.collections(kind))
            .sorted { ($0.year ?? 0) > ($1.year ?? 0) }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PageHeader(title: title, kicker: kicker, subtitle: subtitle(items))
                ForEach(Array(items.enumerated()), id: \.element.id) { i, c in
                    NavigationLink(value: Route.collection(c)) {
                        YearCard(collection: c, isNewest: i == 0)
                    }
                    .buttonStyle(PressableStyle())
                }
            }
            .padding(.horizontal, Theme.horizontalMargin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .siteBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .siteNavigationBar()
    }

    private var title: String {
        switch kind {
        case .ramadan: "ليالي رمضان"
        case .fard: "تلاوات الفروض"
        case .mushaf: "المصحف المرتّل"
        default: "الإصدارات"
        }
    }

    private var kicker: String {
        switch kind {
        case .ramadan: "التراويح والقيام وأدعية الليالي"
        case .fard: "الفجريات والمغربيات والعشائيات"
        case .mushaf: "مصاحف مرتّلة من رمضان"
        default: "تسجيلات مختارة"
        }
    }

    private func subtitle(_ items: [CatalogCollection]) -> String {
        let years = items.compactMap(\.year)
        guard let lo = years.min(), let hi = years.max() else { return "" }
        return "\(ArabicText.count(Set(years).count, .year)) · من \(ArabicText.digits(lo)) إلى \(ArabicText.digits(hi))هـ"
    }
}

/// `.yk`: an arched year card — the year in gold Amiri, a lozenge rule, three numbers,
/// a faint eight-point watermark and little corner brackets. Pearl by day, dark by night.
struct YearCard: View {
    let collection: CatalogCollection
    var isNewest = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        let gold = dark ? Theme.rgb(0xC9A24B) : Theme.rgb(0xB8923F)
        let muted = dark ? Theme.rgb(0xBFA56A) : Theme.rgb(0x7D6E52)
        let number = dark ? Theme.rgb(0xF3D98C) : Theme.rgb(0x3A2A0E)
        let yearFill = dark
            ? LinearGradient(colors: [Theme.rgb(0xF7E3A1), Theme.rgb(0xC9A24B), Theme.rgb(0x8F6A22)], startPoint: .topLeading, endPoint: .bottomTrailing)
            : LinearGradient(colors: [Theme.rgb(0x8F6A22), Theme.rgb(0xC9A24B), Theme.rgb(0x6E4F14)], startPoint: .topLeading, endPoint: .bottomTrailing)

        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(collection.year.map(ArabicText.digits) ?? collection.title)
                    .font(.display(40, relativeTo: .largeTitle))
                    .foregroundStyle(yearFill)
                if let y = collection.year {
                    Text("هـ · \(ArabicText.digits(Int((Double(y) * 0.970229 + 621.5643).rounded())))م")
                        .font(.ui(.caption))
                        .foregroundStyle(muted)
                }
                if collection.kind == .ramadan, collection.nightCount >= 29 {
                    Text("ختمة كاملة")
                        .font(.ui(.caption2, .bold))
                        .foregroundStyle(gold)
                        .padding(.horizontal, 8)
                        .overlay(Capsule().strokeBorder(gold, lineWidth: 1))
                }
            }
            HStack(spacing: 8) {
                LinearGradient(colors: [gold.opacity(0), gold], startPoint: .leading, endPoint: .trailing).frame(height: 1)
                Rectangle().fill(gold).frame(width: 7, height: 7).rotationEffect(.degrees(45))
                LinearGradient(colors: [gold, gold.opacity(0)], startPoint: .leading, endPoint: .trailing).frame(height: 1)
            }
            .padding(.horizontal, 14)
            HStack(spacing: 0) {
                ForEach(Array(stats.enumerated()), id: \.offset) { _, s in
                    VStack(spacing: 0) {
                        Text(ArabicText.digits(s.0)).font(.display(23, relativeTo: .title3)).foregroundStyle(number)
                        Text(s.1).font(.ui(.caption)).foregroundStyle(muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                ArchShape(topRadius: 64, bottomRadius: 22)
                    .fill(dark
                          ? RadialGradient(colors: [Theme.rgb(0x2A1D09), Theme.rgb(0x120D05)], center: .top, startRadius: 0, endRadius: 300)
                          : RadialGradient(colors: [Theme.rgb(0xFFFDF3), Theme.rgb(0xF6ECD1)], center: .top, startRadius: 0, endRadius: 300))
                // The eight-point watermark.
                ZStack {
                    Rectangle().stroke(Theme.rgb(0xC9A24B), lineWidth: 1.6).rotationEffect(.degrees(45)).padding(14)
                    Rectangle().stroke(Theme.rgb(0xC9A24B), lineWidth: 1.6).padding(18)
                    Circle().stroke(Theme.rgb(0xC9A24B), lineWidth: 1.6).frame(width: 30, height: 30)
                }
                .frame(width: 130, height: 130)
                .opacity(dark ? 0.1 : 0.13)
                .frame(maxHeight: .infinity, alignment: .top)
                .padding(.top, 6)
            }
        }
        .clipShape(ArchShape(topRadius: 64, bottomRadius: 22))
        .overlay(ArchShape(topRadius: 64, bottomRadius: 22).stroke(dark ? Theme.rgb(0xC9A24B, 0.7) : Theme.rgb(0xB8923F), lineWidth: 1.5))
        .overlay(ArchShape(topRadius: 58, bottomRadius: 17).inset(by: 6).stroke(gold.opacity(dark ? 0.4 : 0.45), lineWidth: 1))
        .overlay(alignment: .bottom) {
            HStack {
                CornerBracket(color: gold).scaleEffect(x: -1, y: 1)
                Spacer()
                CornerBracket(color: gold)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
        .overlay(alignment: .topTrailing) {
            if isNewest {
                Text("الأحدث")
                    .font(.ui(.caption2, .bold))
                    .foregroundStyle(dark ? Theme.rgb(0x2A1C0A) : Theme.rgb(0xFFFAF0))
                    .padding(.horizontal, 12).padding(.vertical, 2)
                    .background(dark
                                ? LinearGradient(colors: [Theme.rgb(0xF3D98C), Theme.rgb(0xC9A24B)], startPoint: .leading, endPoint: .trailing)
                                : LinearGradient(colors: [Theme.rgb(0x8F6A22), Theme.rgb(0xC9A24B)], startPoint: .leading, endPoint: .trailing),
                                in: .capsule)
                    .padding(.top, 12)
                    .padding(.trailing, 24)
            }
        }
        .shadow(color: dark ? Theme.rgb(0x120D05, 0.4) : Theme.rgb(0x6E4F14, 0.2), radius: 14, y: 12)
        .accessibilityElement(children: .combine)
    }

    private var stats: [(Int, String)] {
        let hours = Int((Double(collection.totalSeconds) / 3600).rounded())
        switch collection.kind {
        case .ramadan:
            return [(collection.tracks.count, collection.tracks.count == 1 ? "مقطع" : "مقطعًا"),
                    (collection.nightCount, "ليلة"),
                    hours >= 1 ? (hours, "ساعة") : (max(1, collection.totalSeconds / 60), "دقيقة")]
        case .fard:
            let t = collection.tracks
            return [(t.filter { $0.prayer == "الفجر" }.count, "فجرية"),
                    (t.filter { $0.prayer == "المغرب" }.count, "مغربية"),
                    (t.filter { $0.prayer == "العشاء" }.count, "عشائية")]
        default:
            return [(collection.tracks.count, "تلاوة"),
                    (Set(collection.tracks.flatMap(\.surahs)).count, "سورة"),
                    hours >= 1 ? (hours, "ساعة") : (max(1, collection.totalSeconds / 60), "دقيقة")]
        }
    }
}

/// A small rounded corner line at the foot of a year card.
private struct CornerBracket: View {
    let color: Color
    var body: some View {
        Path { p in
            p.move(to: CGPoint(x: 16, y: 0))
            p.addLine(to: CGPoint(x: 16, y: 8))
            p.addQuadCurve(to: CGPoint(x: 8, y: 16), control: CGPoint(x: 16, y: 16))
            p.addLine(to: CGPoint(x: 0, y: 16))
        }
        .stroke(color.opacity(0.8), lineWidth: 1.2)
        .frame(width: 16, height: 16)
        .accessibilityHidden(true)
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
            PageHeader(title: "الإصدارات", kicker: "تسجيلات مختارة", subtitle: ArabicText.count(releases.count, .recitation))
                .trackListRow()
            ForEach(years, id: \.self) { y in
                let items = releases.filter { $0.year == y }
                GroupHeader(title: ArabicText.digits(y) + "هـ", detail: ArabicText.count(items.count, .recitation))
                    .trackListRow()
                ForEach(items) { ref in
                    Button { player.play(ref, queue: releases) } label: {
                        TrackRow(ref: ref, detail: ref.collection.title)
                    }
                    .buttonStyle(PressableStyle())
                    .trackListRow()
                    .trackMenu(ref)
                }
            }
        }
        .siteList()
        .navigationTitle("الإصدارات")
        .navigationBarTitleDisplayMode(.inline)
        .siteNavigationBar()
    }
}
