package io.github.mbnalll.nabaazim.tv

import android.content.Context
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

@Serializable
data class Chapter(val start: Double, val title: String, val surah: Int? = null, val approximate: Boolean = false)

@Serializable
data class Track(
    val id: String,
    val url: String,
    val duration: Double = 0.0,
    val surahs: List<Int> = emptyList(),
    val title: String,
    val subtitle: String? = null,
    val night: Int? = null,
    val nightTo: Int? = null,
    val prayer: String? = null,
    val hijriDay: Int? = null,
    val hijriMonth: Int? = null,
    val year: Int? = null,
    val part: String? = null,
    val chapters: List<Chapter> = emptyList(),
    val videoURL: String? = null,
    val isVideo: Boolean = false,
)

@Serializable
data class Collection(
    val id: String,
    val kind: String,
    val title: String,
    val year: Int? = null,
    val summary: String? = null,
    val sourceName: String? = null,
    val sourceURL: String? = null,
    val tracks: List<Track> = emptyList(),
) {
    val totalDuration: Double get() = tracks.sumOf { it.duration }
}

@Serializable
private data class CatalogFile(val surahNames: List<String>, val collections: List<Collection>)

@Serializable
data class Ayah(val number: Int, val start: Double, val text: String, val words: List<Double> = emptyList(), val tafsir: String = "")

@Serializable
data class Nafha(
    val id: String,
    val surah: String,
    val range: String,
    val source: String,
    val duration: Double,
    val audioURL: String,
    val trackID: String? = null,
    val offset: Double = 0.0,
    val added: String? = null,
    val ayat: List<Ayah>,
) {
    fun ayahIndex(time: Double): Int {
        var found = 0
        ayat.forEachIndexed { i, a -> if (a.start <= time + 0.05) found = i }
        return found
    }

    fun wordIndex(time: Double, ayah: Int): Int? {
        var found: Int? = null
        ayat.getOrNull(ayah)?.words?.forEachIndexed { w, t -> if (t <= time + 0.05) found = w }
        return found
    }
}

/** The four doors of the home screen, plus the surahs. */
enum class Section(val title: String, val kinds: List<String>, val note: String) {
    FARD("الفروض", listOf("fard"), "الفجر والمغرب والعشاء"),
    RAMADAN("التراويح", listOf("ramadan"), "ليالي رمضان عامًا بعد عام"),
    MUSHAF("المصحف", listOf("mushaf"), "ختمات مرتّلة سورةً سورة"),
    RELEASES("الإصدارات", listOf("release", "misc"), "إصدارات وتسجيلات نادرة"),
}

object Catalog {
    lateinit var surahNames: List<String>
        private set
    lateinit var collections: List<Collection>
        private set
    lateinit var nafahat: List<Nafha>
        private set
    private lateinit var byTrack: Map<String, Pair<Collection, Int>>

    private val json = Json { ignoreUnknownKeys = true }

    fun load(context: Context) {
        if (::collections.isInitialized) return
        val file = json.decodeFromString<CatalogFile>(context.assets.open("catalog.json").bufferedReader().readText())
        surahNames = file.surahNames
        collections = file.collections.filter { it.tracks.isNotEmpty() }
        byTrack = buildMap {
            for (c in collections) c.tracks.forEachIndexed { i, t -> put(t.id, c to i) }
        }
        nafahat = runCatching {
            json.decodeFromString<List<Nafha>>(context.assets.open("nafahat.json").bufferedReader().readText())
        }.getOrDefault(emptyList())
    }

    fun ref(trackId: String): Pair<Collection, Int>? = byTrack[trackId]

    fun collection(id: String): Collection? = collections.firstOrNull { it.id == id }

    fun collections(section: Section): List<Collection> =
        collections.filter { it.kind in section.kinds }.sortedByDescending { it.year ?: 0 }

    fun surahName(n: Int): String = surahNames.getOrNull(n - 1) ?: ""

    /** Every recitation that contains surah [n], newest first, as one list to play through. */
    fun surah(n: Int): Collection {
        val tracks = collections.sortedByDescending { it.year ?: 0 }
            .flatMap { c -> c.tracks.filter { n in it.surahs }.map { it.copy(subtitle = c.title) } }
        return Collection(id = "surah.$n", kind = "surah", title = "سورة ${surahName(n)}", tracks = tracks)
    }

    fun surahCounts(): List<Pair<Int, Int>> {
        val counts = IntArray(115)
        for (c in collections) for (t in c.tracks) for (s in t.surahs.toSet()) if (s in 1..114) counts[s]++
        return (1..114).filter { counts[it] > 0 }.map { it to counts[it] }
    }

    val videos: List<Pair<Collection, Int>> by lazy {
        collections.flatMap { c -> c.tracks.mapIndexedNotNull { i, t -> if (t.videoURL != null || t.isVideo) c to i else null } }
    }
}

object Ar {
    fun digits(n: Int): String = digits(n.toString())

    fun digits(s: String): String = buildString {
        for (ch in s) append(if (ch in '0'..'9') '٠' + (ch - '0') else ch)
    }

    /** 1:05:09 or 5:09 */
    fun clock(seconds: Double): String {
        val s = seconds.coerceAtLeast(0.0).toLong()
        val h = s / 3600
        val m = (s % 3600) / 60
        val sec = s % 60
        val text = if (h > 0) "%d:%02d:%02d".format(h, m, sec) else "%d:%02d".format(m, sec)
        return digits(text)
    }

    /** «٤٥ دقيقة» or «ساعة و١٠ دقائق» */
    fun length(seconds: Double): String {
        val minutes = (seconds / 60).toInt().coerceAtLeast(1)
        val h = minutes / 60
        val m = minutes % 60
        val hours = when (h) {
            0 -> ""
            1 -> "ساعة"
            2 -> "ساعتان"
            in 3..10 -> "${digits(h)} ساعات"
            else -> "${digits(h)} ساعة"
        }
        val mins = when {
            m == 0 -> ""
            m == 1 -> "دقيقة"
            m == 2 -> "دقيقتان"
            m in 3..10 -> "${digits(m)} دقائق"
            else -> "${digits(m)} دقيقة"
        }
        return listOf(hours, mins).filter { it.isNotEmpty() }.joinToString(" و")
    }

    fun count(n: Int, one: String, two: String, few: String, many: String): String = when {
        n == 1 -> one
        n == 2 -> two
        n % 100 in 3..10 -> "${digits(n)} $few"
        else -> "${digits(n)} $many"
    }

    fun recitations(n: Int) = count(n, "تلاوة واحدة", "تلاوتان", "تلاوات", "تلاوة")
}
