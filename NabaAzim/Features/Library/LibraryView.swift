import NabaKit
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// «مكتبتي»: wird, lists, favourites, downloads, recently heard, most heard and marks.
struct LibraryView: View {
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(DownloadManager.self) private var downloads
    @Environment(\.modelContext) private var context
    @Query(sort: \FavoriteTrack.addedAt, order: .reverse) private var favorites: [FavoriteTrack]
    @Query(sort: \ListeningRecord.updatedAt, order: .reverse) private var records: [ListeningRecord]
    @Query(sort: \Bookmark.createdAt, order: .reverse) private var bookmarks: [Bookmark]
    @Query(sort: \Playlist.createdAt) private var playlists: [Playlist]
    @State private var newListName = ""
    @State private var askingForName = false

    var body: some View {
        NavigationStack {
            List {
                libraryContent
                    // The site's cards: pearl surface instead of the system's white cells.
                    .listRowBackground(Theme.surface)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .siteBackground()
            .siteNavigationBar()
            .navigationTitle("مكتبتي")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Route.self) { RouteView(route: $0) }
            .alert("قائمة جديدة", isPresented: $askingForName) {
                TextField("اسم القائمة", text: $newListName)
                Button("إنشاء") {
                    let name = newListName.trimmingCharacters(in: .whitespaces)
                    context.insert(Playlist(name: name.isEmpty ? "قائمتي \(ArabicText.digits(playlists.count + 1))" : name))
                    try? context.save()
                }
                Button("إلغاء", role: .cancel) {}
            }
        }
    }

    @ViewBuilder private var libraryContent: some View {
                Section {
                    PageHeader(title: "مكتبتي", subtitle: "كل اللي يخصك في مكان واحد. يُحفظ في هذا الجهاز.")
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    WirdPanel()
                }

                Section {
                    ForEach(playlists) { list in
                        NavigationLink(value: Route.playlist(list.id)) {
                            HStack {
                                Text(list.name)
                                Spacer()
                                Text(ArabicText.count(list.trackIDs.count, .recitation))
                                    .font(.ui(.footnote)).foregroundStyle(Theme.secondaryText)
                            }
                        }
                    }
                    .onDelete { idx in idx.forEach { context.delete(playlists[$0]) }; try? context.save() }
                    Button("قائمة جديدة") { newListName = ""; askingForName = true }
                } header: { Text("قوائمي") } footer: {
                    Text("اضغط مطوّلًا على أي تلاوة لإضافتها إلى قائمة.")
                }

                section("المفضلة", refs: favorites.compactMap { app.index.ref(trackID: $0.trackID) },
                        empty: "اضغط مطوّلًا على أي تلاوة لإضافتها")

                Section {
                    let refs = downloads.downloaded.compactMap { app.index.ref(trackID: $0) }
                    if refs.isEmpty {
                        Text("التلاوات المنزّلة تعمل بدون إنترنت").font(.ui(.footnote)).foregroundStyle(Theme.secondaryText)
                    } else {
                        Text("\(ArabicText.count(refs.count, .recitation)) · \(ByteCountFormatter.string(fromByteCount: downloads.totalBytes, countStyle: .file))")
                            .font(.ui(.footnote)).foregroundStyle(Theme.secondaryText)
                        ForEach(refs) { ref in row(ref, queue: refs) }
                            .onDelete { idx in idx.forEach { downloads.remove(refs[$0].track.id) } }
                    }
                } header: { Text("المنزّلة") }

                section("استمعت مؤخرًا",
                        refs: records.filter { $0.duration > 0 }.prefix(15).compactMap { app.index.ref(trackID: $0.trackID) },
                        empty: "ستظهر هنا آخر التلاوات التي استمعت لها")

                let most = records.filter { $0.playCount >= 2 }.sorted { $0.playCount > $1.playCount }.prefix(5)
                if !most.isEmpty {
                    Section("الأكثر استماعًا لديك") {
                        ForEach(Array(most), id: \.trackID) { r in
                            if let ref = app.index.ref(trackID: r.trackID) {
                                Button { player.play(ref) } label: {
                                    TrackRow(ref: ref, detail: "\(ArabicText.digits(r.playCount)) مرات")
                                }
                                .buttonStyle(PressableStyle())
                                .trackListRow()
                                .trackMenu(ref)
                            }
                        }
                    }
                }

                if !bookmarks.isEmpty {
                    Section("العلامات") {
                        ForEach(bookmarks) { b in
                            if let ref = app.index.ref(trackID: b.trackID) {
                                Button {
                                    player.play(TrackRef(track: ref.track, collection: ref.collection, startAt: Int(b.time)), resume: false)
                                } label: {
                                    TrackRow(ref: ref, detail: "عند \(ArabicText.clock(b.time))")
                                }
                                .buttonStyle(PressableStyle())
                                .trackListRow()
                            }
                        }
                        .onDelete { idx in idx.forEach { context.delete(bookmarks[$0]) }; try? context.save() }
                    }
                }

                Section {
                    NavigationLink("الإعدادات") { SettingsView() }
                }
    }

    private func section(_ title: String, refs: [TrackRef], empty: String) -> some View {
        Section(title) {
            if refs.isEmpty {
                Text(empty).font(.ui(.footnote)).foregroundStyle(Theme.secondaryText)
            } else {
                ForEach(refs) { ref in row(ref, queue: refs) }
            }
        }
    }

    private func row(_ ref: TrackRef, queue: [TrackRef]) -> some View {
        Button { player.play(ref, queue: queue) } label: {
            TrackRow(ref: ref, detail: [ref.collection.title, ref.track.subtitle].compactMap { $0 }.joined(separator: " · "))
        }
        .buttonStyle(PressableStyle())
        .trackListRow()
        .trackMenu(ref)
    }
}

/// «وردي اليوم»: today's minutes against the goal, days in a row, and the total.
struct WirdPanel: View {
    @Query private var days: [DailyListening]
    @AppStorage("wirdGoal") private var goal = 20

    var body: some View {
        let byDay = Dictionary(days.map { ($0.day, $0.seconds) }, uniquingKeysWith: +)
        let today = Int((byDay[Wird.dayKey(.now)] ?? 0) / 60)
        let streak = Wird.streak(seconds: byDay, goalMinutes: goal)
        let total = days.reduce(0) { $0 + $1.seconds }
        HStack(spacing: 18) {
            ZStack {
                Circle().stroke(Theme.fill, lineWidth: 9)
                Circle()
                    .trim(from: 0, to: min(1, Double(today) / Double(max(goal, 1))))
                    .stroke(Theme.tint, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(ArabicText.digits(today)).font(.naskh(26, relativeTo: .title2))
                    Text("من \(ArabicText.digits(goal))").font(.ui(.caption2)).foregroundStyle(Theme.secondaryText)
                }
            }
            .frame(width: 84, height: 84)
            .environment(\.layoutDirection, .leftToRight)

            VStack(alignment: .leading, spacing: 4) {
                Text("وِردي اليوم").font(.ui(.headline)).foregroundStyle(Theme.tint)
                Text(today >= goal ? "أتممت وردك اليوم، تقبّل الله." : "باقٍ \(ArabicText.count(goal - today, .minute)) على وردك.")
                    .font(.ui(.subheadline))
                Text("أيام متتالية: \(ArabicText.digits(streak)) · مجموع استماعك: \(Wird.total(total))")
                    .font(.ui(.caption)).foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// One list the listener made: play it, reorder it, rename it, share it.
struct PlaylistView: View {
    let id: UUID
    @Environment(AppModel.self) private var app
    @Environment(PlayerService.self) private var player
    @Environment(\.modelContext) private var context
    @Query private var lists: [Playlist]
    @State private var renaming = false
    @State private var name = ""

    var body: some View {
        if let list = lists.first(where: { $0.id == id }) {
            let refs = list.trackIDs.compactMap { app.index.ref(trackID: $0) }
            List {
                HStack(spacing: 10) {
                    Button { if let f = refs.first { player.play(f, queue: refs, resume: false) } } label: {
                        Label("تشغيل", systemImage: "play.fill").font(.ui(.headline)).padding(.horizontal, 8)
                    }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                    Button {
                        let s = refs.shuffled(); if let f = s.first { player.play(f, queue: s, resume: false) }
                    } label: { Text("عشوائي").font(.ui(.headline)).padding(.horizontal, 8) }
                    .buttonStyle(.bordered).buttonBorderShape(.capsule)
                }
                .disabled(refs.isEmpty)
                .listRowBackground(Color.clear)

                if refs.isEmpty {
                    Text("اضغط مطوّلًا على أي تلاوة واختر «إضافة إلى قائمة».")
                        .font(.ui(.footnote)).foregroundStyle(Theme.secondaryText)
                }
                ForEach(refs) { ref in
                    Button { player.play(ref, queue: refs) } label: {
                        TrackRow(ref: ref, detail: ref.collection.title)
                    }
                    .buttonStyle(PressableStyle())
                    .trackListRow()
                }
                .onDelete { idx in list.trackIDs.remove(atOffsets: idx); try? context.save() }
                .onMove { from, to in list.trackIDs.move(fromOffsets: from, toOffset: to); try? context.save() }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .siteBackground()
            .siteNavigationBar()
            .navigationTitle(list.name)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu("المزيد") {
                        Button("تغيير الاسم") { name = list.name; renaming = true }
                        if let url = PlaylistLink.url(name: list.name, trackIDs: list.trackIDs) {
                            ShareLink("مشاركة القائمة", item: url,
                                      message: Text("قائمة «\(list.name)» من تلاوات الشيخ ناصر القطامي، افتحها في تطبيق نبأ عظيم"))
                        }
                    }
                }
                ToolbarItem(placement: .secondaryAction) { EditButton() }
            }
            .alert("اسم القائمة", isPresented: $renaming) {
                TextField("الاسم", text: $name)
                Button("حفظ") { if !name.isEmpty { list.name = name; try? context.save() } }
                Button("إلغاء", role: .cancel) {}
            }
        } else {
            ContentUnavailableView("القائمة غير موجودة", systemImage: "list.bullet")
        }
    }
}

/// Settings. The appearance follows the device unless the listener picks morning or evening,
/// like the site's moon button.
struct SettingsView: View {
    @Environment(DownloadManager.self) private var downloads
    @Environment(LocationStore.self) private var location
    @Environment(\.modelContext) private var context
    @AppStorage("allowCellularDownloads") private var allowCellular = true
    @AppStorage("wirdGoal") private var goal = 20
    @AppStorage("softStart") private var softStart = true
    @AppStorage("appearance") private var appearance: Appearance = .system
    @State private var confirmDelete = false
    @State private var backupURL: URL?
    @State private var importing = false
    @State private var importMessage: String?

    var body: some View {
        Form {
            Section("وِردي") {
                Stepper("الهدف اليومي: \(ArabicText.count(goal, .minute))", value: $goal, in: 5...180, step: 5)
            }

            Section {
                Toggle("بداية هادئة", isOn: $softStart)
            } footer: {
                Text("يبدأ الصوت خافتًا ثم يعلو تدريجيًا خلال ثانية ونصف.")
            }

            Section {
                LabeledContent("المدينة", value: location.coordinate.name)
                Button(location.isLocating ? "جارٍ تحديد موقعك…" : "استخدم موقعي") { location.useMyLocation() }
                    .disabled(location.isLocating)
                if location.coordinate != .riyadh {
                    Button("العودة إلى الرياض") { location.useRiyadh() }
                }
            } header: { Text("مواقيت الصلاة") } footer: {
                Text(location.denied
                     ? "الموقع غير مسموح. فعّله من إعدادات الجهاز إن أردت مواقيت مدينتك."
                     : "حساب أم القرى. يُستخدم موقعك على جهازك فقط لحساب المواقيت، ولا يُرسل لأي جهة.")
            }

            Section {
                Toggle("التنزيل عبر بيانات الجوال", isOn: $allowCellular)
                Button("حذف كل التنزيلات", role: .destructive) { confirmDelete = true }
                    .disabled(downloads.downloaded.isEmpty)
            } header: { Text("التنزيل") }

            Section("المظهر") {
                Picker("الوضع", selection: $appearance) {
                    Text("حسب الجهاز").tag(Appearance.system)
                    Text("نهاري").tag(Appearance.light)
                    Text("ليلي").tag(Appearance.dark)
                }
            }

            Section {
                if let backupURL {
                    ShareLink("حفظ النسخة الاحتياطية", item: backupURL)
                } else {
                    Button("تجهيز نسخة احتياطية") { backupURL = try? context.exportBackup(wirdGoal: goal) }
                }
                Button("استرجاع من نسخة") { importing = true }
                if let importMessage { Text(importMessage).font(.ui(.footnote)).foregroundStyle(Theme.secondaryText) }
            } header: { Text("النسخة الاحتياطية") } footer: {
                Text("تشمل المفضلة، والقوائم، والعلامات، ومواضع الاستماع، ووردك. احفظها في الملفات أو أرسلها لنفسك.")
            }

            Section("المصادر") {
                Link("موقع نبأ عظيم", destination: URL(string: "https://nasser-qatami.github.io/qatami/")!)
                Text("التسجيلات مستضافة لدى مصادرها، ومنها أرشيف الإنترنت.")
                    .font(.ui(.footnote)).foregroundStyle(Theme.secondaryText)
            }

            Section("الخصوصية") {
                // App Store guideline 5.1.1: a privacy policy link inside the app. Replace with the real page before release.
                Link("سياسة الخصوصية", destination: URL(string: "https://nasser-qatami.github.io/qatami/privacy")!)
                Text("لا يجمع التطبيق أي بيانات شخصية. كل ما تحفظه يبقى على جهازك.")
                    .font(.ui(.footnote)).foregroundStyle(Theme.secondaryText)
            }
        }
        .scrollContentBackground(.hidden)
        .siteBackground()
            .siteNavigationBar()
        .navigationTitle("الإعدادات")
        .confirmationDialog("حذف كل التنزيلات؟", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("حذف", role: .destructive) { downloads.removeAll() }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result {
                do {
                    goal = try context.importBackup(from: url)
                    importMessage = "تم الاسترجاع."
                } catch {
                    importMessage = "تعذّر قراءة الملف."
                }
            }
        }
    }
}
