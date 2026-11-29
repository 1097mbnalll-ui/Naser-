import NabaKit
import SwiftData
import SwiftUI

/// «مكتبتي»: favourites, downloads, recently heard and marks. Settings is a word at the bottom.
struct LibraryView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.modelContext) private var context
    @Query(sort: \FavoriteTrack.addedAt, order: .reverse) private var favorites: [FavoriteTrack]
    @Query(sort: \ListeningRecord.updatedAt, order: .reverse) private var records: [ListeningRecord]
    @Query(sort: \Bookmark.createdAt, order: .reverse) private var bookmarks: [Bookmark]

    var body: some View {
        NavigationStack {
            List {
                section("المفضلة", refs: favorites.compactMap { app.index.ref(trackID: $0.trackID) },
                        empty: "اضغط مطوّلًا على أي تلاوة لإضافتها")

                Section {
                    let refs = downloads.downloaded.compactMap { app.index.ref(trackID: $0) }
                    if refs.isEmpty {
                        Text("التلاوات المنزّلة تعمل بدون إنترنت").font(.footnote).foregroundStyle(Theme.secondaryText)
                    } else {
                        Text("\(ArabicText.count(refs.count, .recitation)) · \(ByteCountFormatter.string(fromByteCount: downloads.totalBytes, countStyle: .file))")
                            .font(.footnote).foregroundStyle(Theme.secondaryText)
                        ForEach(refs) { ref in row(ref, queue: refs) }
                            .onDelete { idx in idx.forEach { downloads.remove(refs[$0].track.id) } }
                    }
                } header: { Text("المنزّلة") }

                section("استمعت مؤخرًا",
                        refs: records.prefix(15).compactMap { app.index.ref(trackID: $0.trackID) },
                        empty: "ستظهر هنا آخر التلاوات التي استمعت لها")

                if !bookmarks.isEmpty {
                    Section("العلامات") {
                        ForEach(bookmarks) { b in
                            if let ref = app.index.ref(trackID: b.trackID) {
                                Button {
                                    player.play(TrackRef(track: ref.track, collection: ref.collection, startAt: Int(b.time)), resume: false)
                                } label: {
                                    TrackRow(ref: ref, detail: "عند \(ArabicText.clock(b.time))")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .onDelete { idx in idx.forEach { context.delete(bookmarks[$0]) }; try? context.save() }
                    }
                }

                Section {
                    NavigationLink("الإعدادات") { SettingsView() }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle("مكتبتي")
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
        }
    }

    private func section(_ title: String, refs: [TrackRef], empty: String) -> some View {
        Section(title) {
            if refs.isEmpty {
                Text(empty).font(.footnote).foregroundStyle(Theme.secondaryText)
            } else {
                ForEach(refs) { ref in row(ref, queue: refs) }
            }
        }
    }

    private func row(_ ref: TrackRef, queue: [TrackRef]) -> some View {
        Button { player.play(ref, queue: queue) } label: {
            TrackRow(ref: ref, detail: [ref.collection.title, ref.track.subtitle].compactMap { $0 }.joined(separator: " · "))
        }
        .buttonStyle(.plain)
        .trackMenu(ref)
    }
}

/// Settings. No in-app light/dark switch: Apple asks apps to follow the system appearance.
struct SettingsView: View {
    @Environment(DownloadManager.self) private var downloads
    @AppStorage("allowCellularDownloads") private var allowCellular = true
    @State private var confirmDelete = false

    var body: some View {
        Form {
            Section {
                Toggle("التنزيل عبر بيانات الجوال", isOn: $allowCellular)
                Button("حذف كل التنزيلات", role: .destructive) { confirmDelete = true }
                    .disabled(downloads.downloaded.isEmpty)
            } header: { Text("التنزيل") } footer: {
                Text("المظهر الفاتح والغامق يتبع إعداد جهازك.")
            }

            Section("المصادر") {
                Link("موقع نبأ عظيم", destination: URL(string: "https://nasser-qatami.github.io/qatami/")!)
                Text("التسجيلات مستضافة لدى مصادرها، ومنها أرشيف الإنترنت.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }

            Section("الخصوصية") {
                // App Store guideline 5.1.1: a privacy policy link inside the app. Replace with the real page before release.
                Link("سياسة الخصوصية", destination: URL(string: "https://nasser-qatami.github.io/qatami/privacy")!)
                Text("لا يجمع التطبيق أي بيانات شخصية. المفضلة والسجل محفوظة على جهازك فقط.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .navigationTitle("الإعدادات")
        .confirmationDialog("حذف كل التنزيلات؟", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("حذف", role: .destructive) { downloads.removeAll() }
        }
    }
}
