package io.github.mbnalll.nabaazim.tv

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.tv.material3.Border
import androidx.tv.material3.ClickableSurfaceDefaults
import androidx.tv.material3.ExperimentalTvMaterial3Api
import androidx.tv.material3.MaterialTheme
import androidx.tv.material3.Surface
import androidx.tv.material3.Text
import androidx.tv.material3.darkColorScheme

object Palette {
    val background = Color(0xFF14100B)
    val card = Color(0xFF221B12)
    val cardFocused = Color(0xFF3A2D1A)
    val gold = Color(0xFFD8B26A)
    val text = Color(0xFFF3ECE0)
    val secondary = Color(0xFFB3A690)
}

object Fonts {
    val naskh = FontFamily(Font(R.font.naskh, FontWeight.Bold))
    val ruqaa = FontFamily(Font(R.font.ruqaa, FontWeight.Bold))
    val quran = FontFamily(Font(R.font.hafs))
}

fun naskh(size: Int, color: Color = Palette.text) =
    TextStyle(fontFamily = Fonts.naskh, fontSize = size.sp, color = color, lineHeight = (size * 1.6).sp)

@Composable
fun NabaTheme(content: @Composable () -> Unit) {
    MaterialTheme(
        colorScheme = darkColorScheme(
            primary = Palette.gold,
            background = Palette.background,
            surface = Palette.card,
            onSurface = Palette.text,
        ),
        content = content,
    )
}

/** Every focusable thing on the TV: a calm card that lifts and gets a gold edge when focused. */
@OptIn(ExperimentalTvMaterial3Api::class)
@Composable
fun Card(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    radius: Dp = 18.dp,
    selected: Boolean = false,
    content: @Composable BoxScope.() -> Unit,
) {
    val shape = RoundedCornerShape(radius)
    Surface(
        onClick = onClick,
        modifier = modifier,
        shape = ClickableSurfaceDefaults.shape(shape = shape),
        colors = ClickableSurfaceDefaults.colors(
            containerColor = if (selected) Palette.cardFocused else Palette.card,
            contentColor = Palette.text,
            focusedContainerColor = Palette.cardFocused,
            focusedContentColor = Palette.text,
            pressedContainerColor = Palette.cardFocused,
        ),
        border = ClickableSurfaceDefaults.border(
            focusedBorder = Border(BorderStroke(3.dp, Palette.gold), shape = shape),
        ),
        scale = ClickableSurfaceDefaults.scale(focusedScale = 1.04f),
        content = content,
    )
}

@Composable
fun ScreenTitle(title: String, note: String? = null, modifier: Modifier = Modifier) {
    Column(modifier.padding(bottom = 20.dp)) {
        Text(title, style = naskh(34, Palette.gold))
        if (note != null) Text(note, style = naskh(18, Palette.secondary))
    }
}
