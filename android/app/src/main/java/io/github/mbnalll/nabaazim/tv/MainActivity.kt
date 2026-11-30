package io.github.mbnalll.nabaazim.tv

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.LayoutDirection
import kotlinx.coroutines.delay

sealed interface Screen {
    data object Home : Screen
    data class Years(val section: Section) : Screen
    data class Tracks(val collectionId: String) : Screen
    data object Surahs : Screen
    data class Surah(val number: Int) : Screen
    data object Player : Screen
    data object Nafahat : Screen
}

class MainActivity : ComponentActivity() {
    private lateinit var playback: Playback

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        Catalog.load(this)
        playback = Playback(applicationContext)
        setContent {
            // Arabic only: right to left whatever the TV's language is.
            CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
                NabaTheme { App(playback) }
            }
        }
    }

    override fun onStart() {
        super.onStart()
        playback.connect()
    }

    override fun onStop() {
        playback.disconnect()
        super.onStop()
    }
}

@androidx.compose.runtime.Composable
private fun App(playback: Playback) {
    val stack = remember { mutableStateListOf<Screen>(Screen.Home) }
    val screen = stack.last()
    fun open(s: Screen) {
        if (s == Screen.Player && stack.last() == Screen.Player) return
        stack.add(s)
    }

    LaunchedEffect(Unit) {
        while (true) {
            playback.tick()
            delay(500)
        }
    }

    BackHandler(enabled = stack.size > 1) { stack.removeAt(stack.lastIndex) }

    Box(Modifier.fillMaxSize().background(Palette.background)) {
        when (screen) {
            Screen.Home -> HomeScreen(playback, ::open)
            is Screen.Years -> YearsScreen(screen.section, ::open)
            is Screen.Tracks -> Catalog.collection(screen.collectionId)?.let {
                TracksScreen(it, playback, ::open)
            }
            Screen.Surahs -> SurahsScreen(::open)
            is Screen.Surah -> TracksScreen(Catalog.surah(screen.number), playback, ::open)
            Screen.Player -> PlayerScreen(playback)
            Screen.Nafahat -> NafahatScreen(playback) { trackId, at ->
                playback.playTrack(trackId, at)
                stack.removeAt(stack.lastIndex)
                open(Screen.Player)
            }
        }
    }
}
