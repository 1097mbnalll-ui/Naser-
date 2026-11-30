package io.github.mbnalll.nabaazim.tv

import android.content.ComponentName
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.session.MediaController
import androidx.media3.session.SessionToken

/** The screens' view of the player in [PlaybackService], plus «أكمل من حيث توقفت». */
class Playback(private val context: Context) {
    var controller by mutableStateOf<MediaController?>(null)
        private set
    var isPlaying by mutableStateOf(false)
        private set
    var currentId by mutableStateOf<String?>(null)
        private set
    var queueTitle by mutableStateOf("")
        private set
    var position by mutableStateOf(0.0)
        private set
    var duration by mutableStateOf(0.0)
        private set
    var isVideo by mutableStateOf(false)
        private set

    private val prefs = context.getSharedPreferences("playback", Context.MODE_PRIVATE)
    private var pending: (() -> Unit)? = null
    private var lastSave = 0L

    val current: Track? get() = currentId?.let { id -> Catalog.ref(id)?.let { (c, i) -> c.tracks[i] } }

    /** The last recitation listened to and where, if it was not finished. */
    val resume: Pair<Track, Double>?
        get() {
            val id = prefs.getString("lastId", null) ?: return null
            val (c, i) = Catalog.ref(id) ?: return null
            val t = c.tracks[i]
            val at = prefs.getFloat("lastPos", 0f).toDouble()
            return if (at > 30 && at < t.duration - 60) t to at else null
        }

    fun connect() {
        if (controller != null) return
        val token = SessionToken(context, ComponentName(context, PlaybackService::class.java))
        val future = MediaController.Builder(context, token).buildAsync()
        future.addListener({
            val c = runCatching { future.get() }.getOrNull() ?: return@addListener
            controller = c
            c.addListener(object : Player.Listener {
                override fun onEvents(player: Player, events: Player.Events) = sync()
            })
            sync()
            pending?.invoke()
            pending = null
        }, ContextCompat.getMainExecutor(context))
    }

    fun disconnect() {
        save()
        controller?.release()
        controller = null
    }

    /** Plays [collection] from track [index]; the rest of the list follows. */
    fun play(collection: Collection, index: Int, startAt: Double = 0.0, video: Boolean = false) {
        val c = controller ?: run { pending = { play(collection, index, startAt, video) }; connect(); return }
        val track = collection.tracks[index]
        val videoURL = track.videoURL
        if (video && videoURL != null) {
            // The video is a different file: play it on its own.
            c.setMediaItem(item(track, collection, videoURL), (startAt * 1000).toLong())
        } else {
            val items = collection.tracks.map { item(it, collection, it.url) }
            c.setMediaItems(items, index, (startAt * 1000).toLong())
        }
        isVideo = video && videoURL != null || track.isVideo
        queueTitle = collection.title
        c.prepare()
        c.play()
        sync()
    }

    fun playTrack(trackId: String, startAt: Double = 0.0) {
        val (c, i) = Catalog.ref(trackId) ?: return
        play(c, i, startAt)
    }

    /** Switches the same recitation between صوت and مرئي, keeping the place. */
    fun toggleVideo() {
        val id = currentId ?: return
        val (c, i) = Catalog.ref(id) ?: return
        if (c.tracks[i].videoURL == null) return
        play(c, i, position, video = !isVideo)
    }

    fun toggle() {
        val c = controller ?: return
        if (c.isPlaying) c.pause() else {
            if (c.playbackState == Player.STATE_ENDED) c.seekTo(0)
            c.play()
        }
    }

    fun pause() { controller?.pause() }

    fun seek(seconds: Double) {
        controller?.seekTo((seconds.coerceIn(0.0, duration.coerceAtLeast(0.0)) * 1000).toLong())
        position = seconds
    }

    fun skip(by: Double) = seek(position + by)

    /** Next chapter of a long recitation, else the next recitation. */
    fun next() {
        val t = current ?: return
        val next = t.chapters.firstOrNull { it.start > position + 1 }
        if (next != null) seek(next.start) else controller?.seekToNextMediaItem()
    }

    fun previous() {
        val t = current ?: return
        val starts = t.chapters.map { it.start }.filter { it < position - 3 }
        when {
            starts.isNotEmpty() -> seek(starts.max())
            position > 5 -> seek(0.0)
            else -> controller?.seekToPreviousMediaItem()
        }
    }

    fun chapter(): Chapter? = current?.chapters?.lastOrNull { it.start <= position + 0.5 }

    /** Called twice a second by the screens. */
    fun tick() {
        val c = controller ?: return
        position = c.currentPosition / 1000.0
        val d = c.duration
        duration = if (d > 0) d / 1000.0 else current?.duration ?: 0.0
        if (System.currentTimeMillis() - lastSave > 5000) save()
    }

    private fun sync() {
        val c = controller ?: return
        isPlaying = c.isPlaying
        val id = c.currentMediaItem?.mediaId
        if (id != null && id != currentId) {
            currentId = id
            if (!isVideo) isVideo = current?.isVideo == true
        }
        tick()
    }

    private fun save() {
        val id = currentId ?: return
        lastSave = System.currentTimeMillis()
        prefs.edit().putString("lastId", id).putFloat("lastPos", position.toFloat()).apply()
    }

    private fun item(t: Track, c: Collection, url: String): MediaItem =
        MediaItem.Builder()
            .setMediaId(t.id)
            .setUri(url)
            .setMediaMetadata(
                MediaMetadata.Builder()
                    .setTitle(t.title)
                    .setArtist("الشيخ ناصر القطامي")
                    .setAlbumTitle(c.title)
                    .build()
            )
            .build()
}
