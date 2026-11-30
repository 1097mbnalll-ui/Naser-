import NabaKit
import SwiftUI

/// «السور»: the site's surah grid — a card per surah with its number in an eight-point seal.
struct SurahListView: View {
    enum Order: String, CaseIterable { case mushaf = "ترتيب المصحف", most = "الأكثر تلاوة" }
    enum Kind: String, CaseIterable { case all = "الكل", makki = "مكية", madani = "مدنية", many = "أكثر من تسجيل" }

    @Environment(AppModel.self) private var app
    @State private var order: Order = .mushaf
    @State private var kind: Kind = .all

    var body: some View {
        let base = app.index.surahCounts.filter { item in
            switch kind {
            case .all: true
            case .makki: !app.index.isMadani(item.surah)
            case .madani: app.index.isMadani(item.surah)
            case .many: item.count > 1
            }
        }
        let counts = order == .mushaf ? base : base.sorted { $0.count > $1.count }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                PageHeader(title: "السور", kicker: "تصفّح حسب السورة",
                           subtitle: "\(ArabicText.count(app.index.surahCounts.count, .surah)) بصوت الشيخ")
                PillPicker(selection: $order, options: Order.allCases) { $0.rawValue }
                PillPicker(selection: $kind, options: Kind.allCases) { $0.rawValue }
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(counts, id: \.surah) { item in
                        NavigationLink(value: Route.surah(item.surah)) {
                            SurahCard(number: item.surah, name: app.index.surahName(item.surah),
                                      info: app.index.surahInfo(item.surah), count: item.count)
                        }
                        .buttonStyle(PressableStyle())
                    }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, Theme.horizontalMargin)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .siteBackground()
        .navigationTitle("السور")
        .navigationBarTitleDisplayMode(.inline)
        .siteNavigationBar()
    }
}

/// `.s-card`: the number in a seal, the name in Amiri, its kind and how many recordings (gold dots).
private struct SurahCard: View {
    let number: Int
    let name: String
    let info: String?
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                EightPointSeal(fill: Color.clear, stroke: Theme.lineStrong, lineWidth: 1.5, cornerRadius: 2)
                    .padding(-2)
                Text(ArabicText.digits(number))
                    .font(.ui(.caption2, .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .font(.display(19, relativeTo: .headline))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text([info, ArabicText.count(count, .recitation)].compactMap { $0 }.joined(separator: " · "))
                    .font(.ui(.caption2))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(spacing: 3) {
                    ForEach(0..<min(count, 6), id: \.self) { _ in
                        Circle().fill(Theme.gold).frame(width: 5, height: 5)
                    }
                }
                .padding(.top, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

/// Every recitation of one surah, starting at the surah inside longer recordings.
struct SurahView: View {
    let surah: Int
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player

    var body: some View {
        let refs = app.index.recitations(ofSurah: surah)
        List {
            HStack(spacing: 16) {
                ZStack {
                    EightPointSeal(fill: Theme.goldSoft, stroke: Theme.lineStrong, lineWidth: 2, cornerRadius: 3)
                    Text(ArabicText.digits(surah)).font(.display(24, relativeTo: .title2)).foregroundStyle(Theme.accent)
                }
                .frame(width: 76, height: 76)
                PageHeader(title: "سورة \(app.index.surahName(surah))",
                           subtitle: [app.index.surahInfo(surah), ArabicText.count(refs.count, .recitation)]
                               .compactMap { $0 }.joined(separator: " · "))
            }
            .trackListRow()

            OrnamentDivider().trackListRow()

            ForEach(refs) { ref in
                Button { player.play(ref, queue: refs, resume: false) } label: {
                    TrackRow(ref: ref, title: where_(ref), detail: startNote(ref))
                }
                .buttonStyle(PressableStyle())
                .trackListRow()
                .trackMenu(ref)
            }
        }
        .siteList()
        .navigationTitle(app.index.surahName(surah))
        .navigationBarTitleDisplayMode(.inline)
        .siteNavigationBar()
    }

    /// «الليلة ١٩ · رمضان ١٤٤٤» or «الفجر · ١٤٤٢».
    private func where_(_ ref: TrackRef) -> String {
        let year = ref.year.map(ArabicText.digits) ?? ""
        if let n = ref.track.night { return "الليلة \(ArabicText.digits(n)) · رمضان \(year)" }
        if let p = ref.track.prayer { return "\(p) · \(year)" }
        return [ref.track.title, year].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func startNote(_ ref: TrackRef) -> String? {
        ref.startAt >= 60 ? "تبدأ السورة من الدقيقة \(ArabicText.digits(ref.startAt / 60))" : nil
    }
}
