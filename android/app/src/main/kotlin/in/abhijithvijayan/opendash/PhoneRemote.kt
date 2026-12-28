package `in`.abhijithvijayan.opendash

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.spec.MGF1ParameterSpec
import java.security.spec.PKCS8EncodedKeySpec
import javax.crypto.Cipher
import javax.crypto.spec.OAEPParameterSpec
import javax.crypto.spec.PSource

/// What the rider's phone app may ask of the dashboard over the scooter's own
/// command service: how things stand, and to unlock, lock, open the boot or
/// change the layout. The request comes in as a broadcast and the answer goes
/// back as its result.
///
/// The PIN crosses the home network, so a request is sealed with this
/// scooter's public key and carries a number that is good for one request.
/// Whether to do it, and every check, is Dart's (`lib/state/phone_remote.dart`).
object PhoneRemote {
    private const val NONCE_MS = 90_000L
    private const val ANSWER_MS = 25_000L
    private val main = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var nonce: String? = null
    private var nonceAt = 0L

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "in.abhijithvijayan.opendash.remote")
    }

    private fun b64(b: ByteArray) = Base64.encodeToString(b, Base64.NO_WRAP or Base64.URL_SAFE or Base64.NO_PADDING)

    /// Made once and kept in the app's private storage: (private, public).
    private fun keys(context: Context): Pair<PrivateKey, ByteArray> {
        val priv = File(context.filesDir, "phone_remote.key")
        val pub = File(context.filesDir, "phone_remote.pub")
        if (!priv.isFile || !pub.isFile) {
            val pair = KeyPairGenerator.getInstance("RSA").apply { initialize(2048) }.generateKeyPair()
            priv.writeBytes(pair.private.encoded)
            pub.writeBytes(pair.public.encoded)
        }
        return KeyFactory.getInstance("RSA").generatePrivate(PKCS8EncodedKeySpec(priv.readBytes())) to pub.readBytes()
    }

    @Synchronized
    private fun freshNonce(): String {
        val n = b64(ByteArray(18).also { SecureRandom().nextBytes(it) })
        nonce = n
        nonceAt = SystemClock.elapsedRealtime()
        return n
    }

    /// True once for the number last given out.
    @Synchronized
    private fun spend(n: String): Boolean {
        val ok = n.isNotEmpty() && n == nonce && SystemClock.elapsedRealtime() - nonceAt < NONCE_MS
        nonce = null
        return ok
    }

    private fun open(context: Context, sealed: String): JSONObject {
        val cipher = Cipher.getInstance("RSA/ECB/OAEPPadding")
        cipher.init(
            Cipher.DECRYPT_MODE, keys(context).first,
            OAEPParameterSpec("SHA-256", "MGF1", MGF1ParameterSpec.SHA256, PSource.PSpecified.DEFAULT),
        )
        return JSONObject(String(cipher.doFinal(Base64.decode(sealed, Base64.URL_SAFE)), Charsets.UTF_8))
    }

    private fun askDart(method: String, args: Any?, done: (Map<*, *>?) -> Unit) {
        main.post {
            val ch = channel
            if (ch == null) {
                done(null)
                return@post
            }
            var answered = false
            fun once(v: Map<*, *>?) {
                if (!answered) {
                    answered = true
                    done(v)
                }
            }
            main.postDelayed({ once(mapOf("ok" to false, "why" to "timeout")) }, ANSWER_MS)
            ch.invokeMethod(method, args, object : MethodChannel.Result {
                override fun success(result: Any?) = once(result as? Map<*, *>)
                override fun error(code: String, message: String?, details: Any?) = once(null)
                override fun notImplemented() = once(null)
            })
        }
    }

    fun handle(context: Context, intent: Intent, reply: (String) -> Unit) {
        val hello = intent.action?.endsWith(".HELLO") == true
        fun send(m: Map<*, *>?, withKey: Boolean) {
            val out = JSONObject((m ?: mapOf("ok" to false, "why" to "closed")).mapKeys { it.key.toString() })
            if (withKey) out.put("key", b64(keys(context).second)).put("nonce", freshNonce())
            reply(b64(out.toString().toByteArray()))
        }
        if (hello) return askDart("state", null) { send(it, true) }
        val request = try {
            open(context, intent.getStringExtra("m") ?: "")
        } catch (_: Exception) {
            return send(mapOf("ok" to false, "why" to "unreadable"), false)
        }
        if (!spend(request.optString("n"))) return send(mapOf("ok" to false, "why" to "stale"), false)
        val args = mapOf("do" to request.optString("do"), "pin" to request.optString("pin"), "arg" to request.optString("arg"))
        askDart("act", args) { send(it, false) }
    }
}

/// Not exported: only the system and the scooter's root command service,
/// which the phone talks to, can reach it.
class PhoneRemoteReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        Thread {
            PhoneRemote.handle(context.applicationContext, intent) { data ->
                pending.setResultCode(1)
                pending.setResultData(data)
                pending.finish()
            }
        }.start()
    }
}
