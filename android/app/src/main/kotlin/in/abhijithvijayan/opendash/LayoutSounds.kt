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
/// mode, and one quiet loop while riding whose pace and pitch follow the
/// speed (`lib/layouts/layout_sounds.dart` decides when, and when not to).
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
        .setMaxStreams(3)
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
    private var cueStream = 0

    /// The riding loop: what is wanted, and the stream playing it.
    private class Ride(val id: Int, var volume: Float, var rate: Float, var stream: Int = 0)
    private var ride: Ride? = null

    init {
        pool.setOnLoadCompleteListener { _, id, status ->
            if (status != 0) return@setOnLoadCompleteListener
            ready.add(id)
            waiting?.takeIf { it.first == id }?.let {
                waiting = null
                start(id, it.second)
            }
            ride?.takeIf { it.id == id && it.stream == 0 }?.let(::startRide)
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "rideStop") {
            stopRide()
            return result.success(null)
        }
        if (call.method != "play" && call.method != "ride") return result.notImplemented()
        val asset = call.argument<String>("asset")
        val volume = (call.argument<Double>("volume") ?: 1.0).toFloat().coerceIn(0f, 1f)
        if (asset == null || !asset.startsWith("assets/sounds/")) return result.error("bad_asset", asset, null)
        try {
            val id = samples.getOrPut(asset) {
                val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(asset)
                context.assets.openFd(key).use { pool.load(it, 1) }
            }
            if (call.method == "ride") {
                // SoundPool plays between half and twice the recorded speed.
                follow(id, volume, (call.argument<Double>("rate") ?: 1.0).toFloat().coerceIn(0.5f, 2f))
            } else if (id in ready) {
                start(id, volume)
            } else {
                waiting = id to volume
            }
            result.success(null)
        } catch (e: IOException) {
            result.error("no_asset", asset, null)
        }
    }

    private fun start(id: Int, volume: Float) {
        // One short sound at a time: the newest wins. Above the loop, so it
        // is never the one dropped.
        if (cueStream != 0) pool.stop(cueStream)
        cueStream = pool.play(id, volume, volume, 2, 0, 1f)
    }

    private fun follow(id: Int, volume: Float, rate: Float) {
        val now = ride
        if (now != null && now.id == id) {
            now.volume = volume
            now.rate = rate
            if (now.stream != 0) {
                pool.setVolume(now.stream, volume, volume)
                pool.setRate(now.stream, rate)
            } else if (id in ready) {
                startRide(now)
            }
            return
        }
        stopRide()
        Ride(id, volume, rate).let {
            ride = it
            if (id in ready) startRide(it)
        }
    }

    private fun startRide(r: Ride) {
        r.stream = pool.play(r.id, r.volume, r.volume, 1, -1, r.rate)
    }

    private fun stopRide() {
        ride?.let { if (it.stream != 0) pool.stop(it.stream) }
        ride = null
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        pool.release()
    }
}
