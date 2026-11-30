package io.github.mbnalll.nabaazim.tv

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.itemsIndexed
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.tv.material3.Text

/** The years of one door: فروض ١٤٤٥هـ، فروض ١٤٤٤هـ… */
@Composable
fun YearsScreen(section: Section, open: (Screen) -> Unit) {
    val list = remember(section) { Catalog.collections(section) }
    val first = remember { FocusRequester() }
    Column(Modifier.fillMaxSize().padding(horizontal = 56.dp, vertical = 36.dp)) {
        ScreenTitle(section.title, section.note)
        LazyVerticalGrid(
            columns = GridCells.Fixed(4),
            horizontalArrangement = Arrangement.spacedBy(20.dp),
            verticalArrangement = Arrangement.spacedBy(20.dp),
            contentPadding = PaddingValues(vertical = 8.dp),
        ) {
            itemsIndexed(list) { i, c ->
                Card(
                    onClick = { open(Screen.Tracks(c.id)) },
                    modifier = Modifier.height(140.dp).let { if (i == 0) it.focusRequester(first) else it },
                ) {
                    Column(Modifier.fillMaxSize().padding(22.dp), verticalArrangement = Arrangement.Center) {
                        Text(c.title, style = naskh(24), maxLines = 1, overflow = TextOverflow.Ellipsis)
                        Text(
                            "${Ar.recitations(c.tracks.size)} · ${Ar.length(c.totalDuration)}",
                            style = naskh(15, Palette.secondary), maxLines = 1,
                        )
                    }
                }
            }
        }
    }
    LaunchedEffect(section) { runCatching { first.requestFocus() } }
}

/** The recitations of one year (or of one surah), each one a row to play. */
@Composable
fun TracksScreen(collection: Collection, playback: Playback, open: (Screen) -> Unit) {
    val first = remember { FocusRequester() }
    val playingIndex = collection.tracks.indexOfFirst { it.id == playback.currentId }
    Row(Modifier.fillMaxSize().padding(horizontal = 56.dp, vertical = 36.dp)) {
        Column(Modifier.width(320.dp).padding(end = 36.dp)) {
            ScreenTitle(collection.title)
            collection.summary?.let { Text(it, style = naskh(17, Palette.secondary)) }
            Text(
                "${Ar.recitations(collection.tracks.size)} · ${Ar.length(collection.totalDuration)}",
                style = naskh(17, Palette.gold), modifier = Modifier.padding(top = 12.dp),
            )
            collection.sourceName?.let {
                Text("المصدر: $it", style = naskh(14, Palette.secondary), modifier = Modifier.padding(top = 24.dp))
            }
        }
        LazyColumn(
            Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(10.dp),
            contentPadding = PaddingValues(vertical = 8.dp, horizontal = 8.dp),
        ) {
            itemsIndexed(collection.tracks) { i, t ->
                val playing = i == playingIndex
                Card(
                    onClick = {
                        if (!playing) playback.play(collection, i)
                        open(Screen.Player)
                    },
                    modifier = Modifier.fillMaxWidth().height(78.dp)
                        .let { if (i == maxOf(playingIndex, 0)) it.focusRequester(first) else it },
                    radius = 14.dp,
                    selected = playing,
                ) {
                    Row(Modifier.fillMaxSize().padding(horizontal = 24.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            Ar.digits(t.night ?: (i + 1)),
                            style = naskh(20, Palette.gold),
                            modifier = Modifier.width(52.dp),
                        )
                        Column(Modifier.weight(1f)) {
                            Text(t.title, style = naskh(21), maxLines = 1, overflow = TextOverflow.Ellipsis)
                            val sub = listOfNotNull(t.subtitle, t.prayer?.takeIf { t.subtitle?.contains(it) != true })
                                .joinToString(" · ")
                            if (sub.isNotEmpty()) Text(sub, style = naskh(15, Palette.secondary), maxLines = 1, overflow = TextOverflow.Ellipsis)
                        }
                        if (t.videoURL != null || t.isVideo) Text("مرئي  ", style = naskh(15, Palette.gold))
                        Text(
                            if (playing) "يُتلى الآن" else Ar.length(t.duration),
                            style = naskh(16, if (playing) Palette.gold else Palette.secondary),
                        )
                    }
                }
            }
        }
    }
    LaunchedEffect(collection.id) { runCatching { first.requestFocus() } }
}

@Composable
fun SurahsScreen(open: (Screen) -> Unit) {
    val list = remember { Catalog.surahCounts() }
    val first = remember { FocusRequester() }
    Column(Modifier.fillMaxSize().padding(horizontal = 56.dp, vertical = 36.dp)) {
        ScreenTitle("السور", "كل تلاوات السورة في مكان واحد، الأحدث أولًا")
        LazyVerticalGrid(
            columns = GridCells.Fixed(6),
            horizontalArrangement = Arrangement.spacedBy(16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            contentPadding = PaddingValues(vertical = 8.dp),
        ) {
            items(list, key = { it.first }) { (n, count) ->
                Card(
                    onClick = { open(Screen.Surah(n)) },
                    modifier = Modifier.height(96.dp).let { if (n == list.first().first) it.focusRequester(first) else it },
                    radius = 14.dp,
                ) {
                    Column(Modifier.fillMaxSize().padding(horizontal = 16.dp), verticalArrangement = Arrangement.Center) {
                        Text(Catalog.surahName(n), style = naskh(21), maxLines = 1)
                        Text("${Ar.digits(n)} · ${Ar.recitations(count)}", style = naskh(13, Palette.secondary), maxLines = 1)
                    }
                }
            }
        }
    }
    LaunchedEffect(Unit) { runCatching { first.requestFocus() } }
}
