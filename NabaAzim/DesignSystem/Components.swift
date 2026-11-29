import NabaKit
import SwiftData
import SwiftUI

/// «الفروض           الكل»
struct SectionHeader: View {
    let title: String
    var link: String? = nil
    var route: Route? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.title3.bold())
            Spacer()
            if let link, let route {
                NavigationLink(value: route) {
                    Text(link).font(.subheadline.weight(.medium))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Years as large numbers only — no cards, no icons.
struct YearRail: View {
    struct Item: Identifiable {
        let collection: CatalogCollection
        let caption: String
        var id: String { collection.id }
    }

    let items: [Item]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 28) {
                ForEach(items) { item in
                    NavigationLink(value: Route.collection(item.collection)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.collection.year.map(ArabicText.digits) ?? item.collection.title)
                                .font(.naskh(30, relativeTo: .title))
                                .foregroundStyle(.primary)
                            Text(item.caption)
                                .font(.caption)
                                .foregroundStyle(Theme.secondaryText)
                        }
                        .frame(minWidth: 56, minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(item.collection.title)، \(item.caption)")
                }
            }
            .padding(.horizontal, Theme.horizontalMargin)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Theme.horizontalMargin)
    }
}

/// One line in a list: a big number (night or day), what is recited, and how long.
struct TrackRow: View {
    let ref: TrackRef
    var number: String? = nil
    var title: String? = nil
    var detail: String? = nil

    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads

    private var isCurrent: Bool { player.current?.track.id == ref.track.id }

    var body: some View {
        HStack(spacing: 16) {
            if let number {
                Text(number)
                    .font(.naskh(24, relativeTo: .title2))
                    .foregroundStyle(isCurrent ? Theme.tint : Theme.secondaryText)
                    .frame(minWidth: 34)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title ?? ref.track.title)
                    .font(.body)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                if let status {
                    Text(status).font(.caption).foregroundStyle(isCurrent ? Theme.tint : Theme.secondaryText)
                }
            }
            Spacer(minLength: 8)
            Text(ArabicText.shortDuration(seconds: ref.track.duration))
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(.vertical, 10)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    /// Status is a word, never an icon.
    private var status: String? {
        if isCurrent { return player.isPlaying ? "تُشغَّل الآن" : "متوقفة" }
        if let p = downloads.progress[ref.track.id] { return "يُنزَّل \(ArabicText.digits(Int(p * 100)))٪" }
        var parts: [String] = []
        if let detail { parts.append(detail) }
        if downloads.downloaded.contains(ref.track.id) { parts.append("منزّلة") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

/// Long press on any recitation: the secondary actions live here.
struct TrackContextMenu: ViewModifier {
    let ref: TrackRef
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.modelContext) private var context
    @AppStorage("allowCellularDownloads") private var allowCellular = true

    func body(content: Content) -> some View {
        content.contextMenu {
            Button("تشغيل بعد الحالية") { player.playNext(ref) }
            Button(context.isFavorite(ref.track.id) ? "إزالة من المفضلة" : "إضافة إلى المفضلة") {
                context.toggleFavorite(ref.track.id)
            }
            if downloads.downloaded.contains(ref.track.id) {
                Button("حذف التنزيل", role: .destructive) { downloads.remove(ref.track.id) }
            } else if downloads.isDownloading(ref.track.id) {
                Button("إيقاف التنزيل") { downloads.cancel(ref.track.id) }
            } else {
                Button("تنزيل") { downloads.download(ref.track, allowCellular: allowCellular) }
            }
            if let url = ref.track.streamURL {
                ShareLink("مشاركة", item: url, subject: Text(ref.track.title),
                          message: Text("\(ref.track.title) · \(ref.collection.title) — الشيخ ناصر القطامي"))
            }
        }
    }
}

extension View {
    func trackMenu(_ ref: TrackRef) -> some View { modifier(TrackContextMenu(ref: ref)) }
}

/// Resolves a navigation route to its screen.
struct RouteView: View {
    let route: Route

    var body: some View {
        switch route {
        case .collection(let c): CollectionView(collection: c)
        case .allCollections(let k): AllCollectionsView(kind: k)
        case .surah(let s): SurahView(surah: s)
        case .surahs: SurahListView()
        case .releases: ReleasesListView()
        }
    }
}
