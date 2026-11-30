package io.github.mbnalll.nabaazim.tv

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import androidx.tv.material3.Text
import kotlinx.coroutines.delay

/**
 * «نفحات» on the big screen: one clip at a time, the ayah in the Mushaf font with the word
 * being recited lit, التفسير الميسر under it, and «استمع للّيلة كاملة» to open the full recitation.
 */
@Composable
fun NafahatScreen(playback: Playback, listenToFull: (trackId: String, at: Double) -> Unit) {
    val list = Catalog.nafahat
    val context = LocalContext.current
    var index by remember { mutableIntStateOf(0) }
    var time by remember { mutableDoubleStateOf(0.0) }
    var playing by remember { mutableStateOf(true) }
    var showTafsir by remember { mutableStateOf(false) }
    val player = remember {
        ExoPlayer.Builder(context).build().apply { repeatMode = Player.REPEAT_MODE_ONE }
    }
    val playButton = remember { FocusRequester() }
    val n = list[index]

    DisposableEffect(Unit) {
        playback.pause()
        onDispose { player.release() }
    }
    LaunchedEffect(index) {
        player.setMediaItem(MediaItem.fromUri(n.audioURL))
        player.prepare()
        player.play()
        playing = true
        time = 0.0
    }
    LaunchedEffect(Unit) {
        while (true) {
            time = player.currentPosition / 1000.0
            delay(50)
        }
    }

    val ayahIndex = n.ayahIndex(time)
    val ayah = n.ayat[ayahIndex]
    val wordIndex = n.wordIndex(time, ayahIndex)

    Box(
        Modifier.fillMaxSize().background(
            Brush.radialGradient(listOf(Color(0xFF2B2112), Color(0xFF0D0B09)), radius = 1500f)
        )
    ) {
        Column(Modifier.fillMaxSize().padding(horizontal = 80.dp, vertical = 40.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Row(Modifier.fillMaxWidth()) {
                Text("نفحات", style = naskh(26, Palette.gold))
                Spacer(Modifier.weight(1f))
                Text("${Ar.digits(index + 1)} من ${Ar.digits(list.size)}", style = naskh(18, Palette.secondary))
            }
            Spacer(Modifier.weight(1f))
            val words = ayah.text.split(" ")
            val text = buildAnnotatedString {
                words.forEachIndexed { i, w ->
                    val color = when {
                        wordIndex == null -> Palette.text
                        i == wordIndex -> Palette.gold
                        i < wordIndex -> Palette.text
                        else -> Palette.text.copy(alpha = 0.45f)
                    }
                    withStyle(SpanStyle(color = color)) { append(w) }
                    if (i < words.lastIndex) append(" ")
                }
            }
            Text(text, fontFamily = Fonts.quran, fontSize = 44.sp, lineHeight = 84.sp, textAlign = TextAlign.Center)
            Text("${n.surah} · ${Ar.digits(ayah.number)}", style = naskh(20, Palette.secondary), modifier = Modifier.padding(top = 16.dp))
            if (showTafsir) {
                Text(
                    ayah.tafsir,
                    style = naskh(19, Palette.text.copy(alpha = 0.85f)),
                    textAlign = TextAlign.Center,
                    modifier = Modifier.padding(top = 18.dp).fillMaxWidth(0.8f),
                )
            }
            Spacer(Modifier.weight(1f))
            CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
                Box(Modifier.fillMaxWidth(0.7f).height(4.dp).clip(RoundedCornerShape(2.dp)).background(Color(0x33FFFFFF))) {
                    val f = if (n.duration > 0) (time / n.duration).toFloat().coerceIn(0f, 1f) else 0f
                    Box(Modifier.fillMaxWidth(f).fillMaxHeight().background(Palette.gold))
                }
            }
            Spacer(Modifier.height(22.dp))
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                Pill("السابقة", enabled = index > 0) { index-- }
                Pill(if (playing) "إيقاف" else "تشغيل", Modifier.focusRequester(playButton)) {
                    if (playing) player.pause() else player.play()
                    playing = !playing
                }
                Pill("التالية", enabled = index < list.lastIndex) { index++ }
                Pill(if (showTafsir) "إخفاء التفسير" else "التفسير الميسر") { showTafsir = !showTafsir }
                n.trackID?.let { id ->
                    if (Catalog.ref(id) != null) Pill("استمع للّيلة كاملة") { listenToFull(id, n.offset + time) }
                }
            }
        }
    }
    LaunchedEffect(Unit) { runCatching { playButton.requestFocus() } }
}

@Composable
private fun Pill(title: String, modifier: Modifier = Modifier, enabled: Boolean = true, onClick: () -> Unit) {
    Card(onClick = { if (enabled) onClick() }, modifier = modifier.height(56.dp), radius = 28.dp) {
        Text(
            title,
            style = naskh(18, if (enabled) Palette.text else Palette.secondary.copy(alpha = 0.5f)),
            modifier = Modifier.align(Alignment.Center).padding(horizontal = 26.dp),
        )
    }
}
