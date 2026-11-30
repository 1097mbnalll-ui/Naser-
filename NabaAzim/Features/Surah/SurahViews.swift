import NabaKit
import SwiftUI

/// All surahs that have at least one recitation.
struct SurahListView: View {
    enum Order: String, CaseIterable { case mushaf = "ترتيب المصحف", most = "الأكثر تلاوة" }

    @Environment(AppModel.self) private var app
    enum Kind: String, CaseIterable { case all = "الكل", makki = "مكية", madani = "مدنية", many = "أكثر من تسجيل" }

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
        List {
            Picker("الترتيب", selection: $order) {
                ForEach(Order.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            Picker("النوع", selection: $kind) {
                ForEach(Kind.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.menu)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            ForEach(counts, id: \.surah) { item in
                NavigationLink(value: Route.surah(item.surah)) {
                    HStack(spacing: 14) {
                        Text(ArabicText.digits(item.surah))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Theme.secondaryText)
                            .frame(minWidth: 28)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(app.index.surahName(item.surah)).font(.naskh(22, relativeTo: .title3))
                            if let info = app.index.surahInfo(item.surah) {
                                Text(info).font(.caption).foregroundStyle(Theme.secondaryText)
                            }
                        }
                        Spacer()
                        Text(ArabicText.count(item.count, .recitation)).font(.footnote).foregroundStyle(Theme.secondaryText)
                    }
                }
                .listRowBackground(Color.clear)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("السور")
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
            VStack(alignment: .leading, spacing: 4) {
                Text("سورة \(app.index.surahName(surah))").font(.naskh(40, relativeTo: .largeTitle))
                Text([app.index.surahInfo(surah), ArabicText.count(refs.count, .recitation)].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(Theme.secondaryText)
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            ForEach(refs) { ref in
                Button { player.play(ref, queue: refs, resume: false) } label: {
                    TrackRow(ref: ref, title: where_(ref), detail: startNote(ref))
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .trackMenu(ref)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle(app.index.surahName(surah))
        .navigationBarTitleDisplayMode(.inline)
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
