package `in`.abhijithvijayan.opendash

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.FlutterInjector
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

/// Plays the short sounds a layout has for starting up and for each drive
/// mode (`lib/layouts/layout_sounds.dart` decides when, and when not to).
///
/// Media usage, so the rider's own volume control covers them. No audio
/// focus is asked for: a second of sound must not pause the phone's music
/// or its navigation voice. Each file is loaded the first time it is
/// wanted and kept.
// TODO(layout-sounds): not yet heard on a scooter. Whether the head unit's
// own speaker plays media audio, and how it sits beside the motor sound,
// is to be checked at a standstill first.
class LayoutSounds(private val context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    companion object {
        private const val CHANNEL = "in.abhijithvijayan.opendash.layout_sounds"
    }

    private val channel = MethodChannel(messenger, CHANNEL).also { it.setMethodCallHandler(this) }
    private val pool = SoundPool.Builder()
        .setMaxStreams(1)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .build()
    private val samples = HashMap<String, Int>()
    private val ready = HashSet<Int>()

    /// Asked for before its file had loaded: only the newest still plays.
    private var waiting: Pair<Int, Float>? = null

    init {
        pool.setOnLoadCompleteListener { _, id, status ->
            if (status != 0) return@setOnLoadCompleteListener
            ready.add(id)
            waiting?.takeIf { it.first == id }?.let {
                waiting = null
                start(id, it.second)
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "play") return result.notImplemented()
        val asset = call.argument<String>("asset")
        val volume = (call.argument<Double>("volume") ?: 1.0).toFloat().coerceIn(0f, 1f)
        if (asset == null || !asset.startsWith("assets/sounds/")) return result.error("bad_asset", asset, null)
        try {
            val id = samples.getOrPut(asset) {
                val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(asset)
                context.assets.openFd(key).use { pool.load(it, 1) }
            }
            if (id in ready) start(id, volume) else waiting = id to volume
            result.success(null)
        } catch (e: IOException) {
            result.error("no_asset", asset, null)
        }
    }

    private fun start(id: Int, volume: Float) {
        pool.play(id, volume, volume, 1, 0, 1f)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        pool.release()
    }
}
