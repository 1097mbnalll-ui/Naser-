package io.github.mbnalll.nabaazim.tv

import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.tv.material3.Text

@Composable
fun HomeScreen(playback: Playback, open: (Screen) -> Unit) {
    val first = remember { FocusRequester() }
    val resume = playback.resume
    LazyColumn(
        Modifier.fillMaxSize(),
        contentPadding = PaddingValues(horizontal = 56.dp, vertical = 36.dp),
        verticalArrangement = Arrangement.spacedBy(28.dp),
    ) {
        item { Header() }

        // «أكمل»: the one thing most people came back for.
        val now = playback.current
        if (now != null || resume != null) item {
            val title = now?.title ?: resume!!.first.title
            val note = if (now != null) "يُتلى الآن · ${playback.queueTitle}" else "أكمل من ${Ar.clock(resume!!.second)}"
            Card(
                onClick = { if (now != null) open(Screen.Player) else { playback.playTrack(resume!!.first.id, resume.second); open(Screen.Player) } },
                modifier = Modifier.fillMaxWidth().height(96.dp).focusRequester(first),
            ) {
                Row(Modifier.fillMaxSize().padding(horizontal = 28.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text(if (now != null) "المشغّل" else "أكمل آخر تلاوة", style = naskh(16, Palette.gold))
                        Text(title, style = naskh(24), maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    Text(note, style = naskh(18, Palette.secondary))
                }
            }
        }

        // The doors: four big tiles and the surahs.
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                Section.entries.forEachIndexed { i, s ->
                    val years = Catalog.collections(s).size
                    Tile(
                        title = s.title,
                        note = s.note,
                        count = Ar.count(years, "عام واحد", "عامان", "أعوام", "عامًا"),
                        modifier = Modifier.weight(1f).let { if (i == 0 && now == null && resume == null) it.focusRequester(first) else it },
                    ) { open(Screen.Years(s)) }
                }
                Tile("السور", "اختر سورة واستمع لكل تلاواتها", Ar.digits(Catalog.surahCounts().size) + " سورة", Modifier.weight(1f)) {
                    open(Screen.Surahs)
                }
            }
        }

        if (Catalog.nafahat.isNotEmpty()) item {
            val n = Catalog.nafahat.first()
            Card(onClick = { open(Screen.Nafahat) }, modifier = Modifier.fillMaxWidth().height(170.dp)) {
                Row(Modifier.fillMaxSize().padding(horizontal = 32.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.width(260.dp)) {
                        Text("نفحات", style = naskh(30, Palette.gold))
                        Text("مقاطع قصيرة تتلألأ فيها الآيات كلمةً كلمة", style = naskh(16, Palette.secondary))
                        Text(Ar.count(Catalog.nafahat.size, "نفحة", "نفحتان", "نفحات", "نفحة"), style = naskh(16, Palette.secondary))
                    }
                    Text(
                        n.ayat.first().text,
                        modifier = Modifier.weight(1f),
                        fontFamily = Fonts.quran,
                        fontSize = 30.sp,
                        lineHeight = 52.sp,
                        color = Palette.text,
                        textAlign = TextAlign.Center,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
        }

        if (Catalog.videos.isNotEmpty()) item {
            Column {
                Text("تلاوات مرئية", style = naskh(22, Palette.gold), modifier = Modifier.padding(bottom = 12.dp))
                LazyRow(horizontalArrangement = Arrangement.spacedBy(18.dp), contentPadding = PaddingValues(vertical = 8.dp)) {
                    items(Catalog.videos) { (c, i) ->
                        val t = c.tracks[i]
                        Card(
                            onClick = { playback.play(c, i, video = t.videoURL != null); open(Screen.Player) },
                            modifier = Modifier.width(300.dp).height(120.dp),
                        ) {
                            Column(Modifier.fillMaxSize().padding(20.dp), verticalArrangement = Arrangement.Center) {
                                Text(t.title, style = naskh(20), maxLines = 1, overflow = TextOverflow.Ellipsis)
                                Text("${c.title} · ${Ar.length(t.duration)}", style = naskh(15, Palette.secondary), maxLines = 1)
                            }
                        }
                    }
                }
            }
        }
    }
    LaunchedEffect(Unit) { runCatching { first.requestFocus() } }
}

@Composable
private fun Header() {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Image(
            painterResource(R.drawable.portrait),
            contentDescription = "الشيخ ناصر القطامي",
            contentScale = ContentScale.Crop,
            alignment = Alignment.TopCenter,
            modifier = Modifier.size(112.dp).clip(CircleShape).border(3.dp, Palette.gold, CircleShape),
        )
        Spacer(Modifier.width(24.dp))
        Column {
            Text("ناصر القطامي", fontFamily = Fonts.ruqaa, fontSize = 46.sp, color = Palette.gold)
            Text("نبأ عظيم · تلاوات الشيخ في الفروض والتراويح", style = naskh(18, Palette.secondary))
        }
    }
}

@Composable
private fun Tile(title: String, note: String, count: String, modifier: Modifier, onClick: () -> Unit) {
    Card(onClick = onClick, modifier = modifier.height(190.dp), radius = 22.dp) {
        Column(Modifier.fillMaxSize().padding(22.dp), verticalArrangement = Arrangement.SpaceBetween) {
            Box(
                Modifier.size(width = 36.dp, height = 4.dp).clip(RoundedCornerShape(2.dp))
                    .border(2.dp, Palette.gold, RoundedCornerShape(2.dp))
            )
            Column {
                Text(title, style = naskh(30))
                Text(note, style = naskh(14, Palette.secondary), maxLines = 2)
                Text(count, style = naskh(15, Palette.gold))
            }
        }
    }
}
