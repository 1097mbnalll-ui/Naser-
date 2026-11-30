package io.github.mbnalll.nabaazim.tv

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Forward30
import androidx.compose.material.icons.filled.Pause
import androidx.compose.material.icons.filled.PlayArrow
import androidx.compose.material.icons.filled.Replay30
import androidx.compose.material.icons.filled.SkipNext
import androidx.compose.material.icons.filled.SkipPrevious
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView
import androidx.tv.material3.Icon
import androidx.tv.material3.Text

@Composable
fun PlayerScreen(playback: Playback) {
    val track = playback.current
    val playButton = remember { FocusRequester() }
    Box(
        Modifier.fillMaxSize().background(
            Brush.radialGradient(listOf(Color(0xFF2E2313), Palette.background), radius = 1400f)
        )
    ) {
        if (track == null) {
            Text("جارٍ التحميل…", style = naskh(24, Palette.secondary), modifier = Modifier.align(Alignment.Center))
            return@Box
        }
        Row(Modifier.fillMaxSize().padding(horizontal = 56.dp, vertical = 40.dp)) {
            Column(Modifier.weight(1f).fillMaxHeight(), horizontalAlignment = Alignment.CenterHorizontally) {
                // The video, or the sheikh's portrait while listening.
                Box(Modifier.weight(1f).fillMaxWidth(), contentAlignment = Alignment.Center) {
                    if (playback.isVideo && playback.controller != null) {
                        AndroidView(
                            factory = { context ->
                                PlayerView(context).apply {
                                    useController = false
                                    resizeMode = AspectRatioFrameLayout.RESIZE_MODE_FIT
                                }
                            },
                            update = { it.player = playback.controller },
                            modifier = Modifier.fillMaxHeight().aspectRatio(16f / 9f).clip(RoundedCornerShape(16.dp)),
                        )
                    } else {
                        Image(
                            painterResource(R.drawable.portrait),
                            contentDescription = null,
                            contentScale = ContentScale.Crop,
                            alignment = Alignment.TopCenter,
                            modifier = Modifier.size(230.dp).clip(CircleShape).border(3.dp, Palette.gold, CircleShape),
                        )
                    }
                }
                Spacer(Modifier.height(20.dp))
                Text(track.title, style = naskh(30), textAlign = TextAlign.Center, maxLines = 1, overflow = TextOverflow.Ellipsis)
                val chapter = playback.chapter()
                val line = listOfNotNull(playback.queueTitle.ifEmpty { null }, chapter?.title).joinToString(" · ")
                Text(line, style = naskh(18, Palette.secondary), maxLines = 1)
                Spacer(Modifier.height(20.dp))
                Progress(playback)
                Spacer(Modifier.height(18.dp))
                Controls(playback, playButton)
            }
            if (track.chapters.size > 1) {
                Spacer(Modifier.width(36.dp))
                Chapters(track, playback, Modifier.width(300.dp).fillMaxHeight())
            }
        }
    }
    LaunchedEffect(track?.id) { runCatching { playButton.requestFocus() } }
}

@Composable
private fun Progress(playback: Playback) {
    val fraction = if (playback.duration > 0) (playback.position / playback.duration).toFloat().coerceIn(0f, 1f) else 0f
    // Time runs left to right, as on every player.
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        Column(Modifier.fillMaxWidth(0.85f)) {
            Box(Modifier.fillMaxWidth().height(6.dp).clip(RoundedCornerShape(3.dp)).background(Color(0x33FFFFFF))) {
                Box(Modifier.fillMaxWidth(fraction).fillMaxHeight().background(Palette.gold))
            }
            Row(Modifier.fillMaxWidth().padding(top = 6.dp)) {
                Text(Ar.clock(playback.position), style = naskh(15, Palette.secondary))
                Spacer(Modifier.weight(1f))
                Text(Ar.clock(playback.duration), style = naskh(15, Palette.secondary))
            }
        }
    }
}

@Composable
private fun Controls(playback: Playback, playButton: FocusRequester) {
    val track = playback.current
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        Row(horizontalArrangement = Arrangement.spacedBy(18.dp), verticalAlignment = Alignment.CenterVertically) {
            Round(Icons.Filled.SkipPrevious, "السابق") { playback.previous() }
            Round(Icons.Filled.Replay30, "رجوع ٣٠ ثانية") { playback.skip(-30.0) }
            Round(
                if (playback.isPlaying) Icons.Filled.Pause else Icons.Filled.PlayArrow,
                if (playback.isPlaying) "إيقاف مؤقت" else "تشغيل",
                big = true,
                modifier = Modifier.focusRequester(playButton),
            ) { playback.toggle() }
            Round(Icons.Filled.Forward30, "تقديم ٣٠ ثانية") { playback.skip(30.0) }
            Round(Icons.Filled.SkipNext, "التالي") { playback.next() }
            if (track?.videoURL != null) {
                Card(onClick = { playback.toggleVideo() }, modifier = Modifier.height(56.dp), radius = 28.dp) {
                    Text(
                        if (playback.isVideo) "صوت فقط" else "مرئي",
                        style = naskh(18, Palette.gold),
                        modifier = Modifier.align(Alignment.Center).padding(horizontal = 26.dp),
                    )
                }
            }
        }
    }
}

@Composable
private fun Round(icon: ImageVector, label: String, big: Boolean = false, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val size = if (big) 84.dp else 60.dp
    Card(onClick = onClick, modifier = modifier.size(size), radius = size / 2) {
        Icon(icon, contentDescription = label, tint = if (big) Palette.gold else Palette.text,
            modifier = Modifier.align(Alignment.Center).size(if (big) 44.dp else 30.dp))
    }
}

@Composable
private fun Chapters(track: Track, playback: Playback, modifier: Modifier) {
    val current = playback.chapter()
    Column(modifier) {
        Text("السور في هذه التلاوة", style = naskh(18, Palette.gold), modifier = Modifier.padding(bottom = 10.dp))
        LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp), contentPadding = PaddingValues(6.dp)) {
            items(track.chapters) { ch ->
                Card(
                    onClick = { playback.seek(ch.start) },
                    modifier = Modifier.fillMaxWidth().height(56.dp),
                    radius = 12.dp,
                    selected = ch == current,
                ) {
                    Row(Modifier.fillMaxSize().padding(horizontal = 18.dp), verticalAlignment = Alignment.CenterVertically) {
                        Text(ch.title, style = naskh(18, if (ch == current) Palette.gold else Palette.text), modifier = Modifier.weight(1f), maxLines = 1)
                        Text(Ar.clock(ch.start), style = naskh(14, Palette.secondary))
                    }
                }
            }
        }
    }
}
