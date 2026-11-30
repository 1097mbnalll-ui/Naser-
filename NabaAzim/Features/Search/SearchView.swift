import NabaKit
import SwiftUI

/// The search tab. Understands surah names, years, «ليلة ٢٧» and prayers, in any combination.
struct SearchView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @State private var query = ""

    var body: some View {
        NavigationStack {
            Group {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    suggestions
                } else {
                    results(SearchEngine.search(query, in: app.index))
                }
            }
            .scrollContentBackground(.hidden)
            .siteBackground()
            .siteNavigationBar()
            .navigationTitle("بحث")
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
        .searchable(text: $query, prompt: "سورة، سنة، ليلة، أو صلاة")
    }

    /// Before typing: examples that teach what the box understands.
    private var suggestions: some View {
        List {
            Section("جرّب") {
                ForEach(["الكهف", "ليلة ٢٧", "١٤٤٤", "فجر", "الملك"], id: \.self) { s in
                    Button(s) { query = s }
                        .font(.naskh(22, relativeTo: .title3))
                        .foregroundStyle(.primary)
                }
            }
            Section {
                NavigationLink("كل السور", value: Route.surahs)
            }
        }
        .listStyle(.plain)
    }

    private func results(_ r: SearchEngine.Results) -> some View {
        List {
            if r.isEmpty {
                ContentUnavailableView.search(text: query)
                    .listRowBackground(Color.clear)
            }
            if let s = r.topSurah {
                NavigationLink(value: Route.surah(s)) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("سورة \(app.index.surahName(s))").font(.naskh(32, relativeTo: .largeTitle))
                        let refs = app.index.recitations(ofSurah: s)
                        Text("\(ArabicText.count(refs.count, .recitation)) من \(ArabicText.count(Set(refs.compactMap(\.year)).count, .year))")
                            .font(.ui(.subheadline)).foregroundStyle(Theme.secondaryText)
                    }
                    .padding(.vertical, 6)
                }
                .listRowBackground(Color.clear)
            }
            if !r.collections.isEmpty {
                Section("الأعوام") {
                    ForEach(r.collections) { c in
                        NavigationLink(c.title, value: Route.collection(c))
                    }
                }
            }
            group("في ليالي رمضان", r.ramadan)
            group("في الصلوات", r.prayers)
            group("تسجيلات أخرى", r.other)
        }
        .listStyle(.plain)
    }

    @ViewBuilder
    private func group(_ title: String, _ refs: [TrackRef]) -> some View {
        if !refs.isEmpty {
            Section(title) {
                ForEach(refs) { ref in
                    Button { player.play(ref, queue: refs, resume: false) } label: {
                        TrackRow(ref: ref, title: label(ref), detail: detail(ref))
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                    .trackMenu(ref)
                }
            }
        }
    }

    private func label(_ ref: TrackRef) -> String {
        let year = ref.year.map(ArabicText.digits) ?? ""
        if let n = ref.track.night { return "الليلة \(ArabicText.digits(n)) · رمضان \(year)" }
        return [ref.track.title, year].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func detail(_ ref: TrackRef) -> String? {
        var parts: [String] = []
        if ref.track.night != nil, let s = ref.track.subtitle { parts.append(s) }
        if ref.track.prayer != nil, let s = ref.track.subtitle { parts.append(s) }
        if ref.startAt >= 60 { parts.append("من الدقيقة \(ArabicText.digits(ref.startAt / 60))") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
