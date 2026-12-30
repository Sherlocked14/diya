package io.github.sherlocked14.diya

import android.Manifest.permission.POST_NOTIFICATIONS
import android.content.Intent
import android.content.pm.PackageManager.PERMISSION_GRANTED
import android.os.Build
import android.os.Bundle
import android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val bell by lazy { LotusBell(applicationContext) }
    private var bellChannel: MethodChannel? = null

    /** The bell that was tapped, until the app takes it. */
    private var tapped: BellPlace? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // An app that comes back from the recent ones gets its old intent again.
        val isFromHistory = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (savedInstanceState == null && !isFromHistory) tapped = BellPlace.of(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        tapped = BellPlace.of(intent) ?: return
        bellChannel?.invokeMethod("tapped", null)
    }

    override fun onResume() {
        super.onResume()
        LotusBell.isAppInFront = true
        bell.clearSeen()
    }

    override fun onPause() {
        LotusBell.isAppInFront = false
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "io.github.sherlocked14.diya/screen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Android heeds this only while the app is in front.
                    "keepOn" -> {
                        if (call.arguments == true) {
                            window.addFlags(FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // What an earlier engine has muted is not on the screen any more.
        LotusBell.muted = null
        bellChannel = MethodChannel(messenger, "io.github.sherlocked14.diya/bell").apply {
            setMethodCallHandler(::onBellCall)
        }
    }

    private fun onBellCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "ringAt" -> bell.ringAt(
                time = call.argument<Number>("at")!!.toLong(),
                title = call.argument<String>("title")!!,
                text = call.argument<String>("text")!!,
                place = BellPlace.of(call.arguments as Map<*, *>),
            )
            "cancel" -> bell.cancel()
            "ask" -> askToNotify()
            "mute" -> {
                LotusBell.muted = BellPlace.of(call.arguments as Map<*, *>)
                bell.clearSeen()
            }
            "unmute" -> {
                // Another lotus may have taken its place already.
                val place = BellPlace.of(call.arguments as Map<*, *>)
                if (LotusBell.muted == place) LotusBell.muted = null
            }
            "takeTapped" -> {
                val place = tapped
                tapped = null
                return result.success(place?.toMap())
            }
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    /** Asks once. After a refusal, Android wants a reason first, and Diya leaves it there. */
    private fun askToNotify() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (checkSelfPermission(POST_NOTIFICATIONS) == PERMISSION_GRANTED) return
        if (shouldShowRequestPermissionRationale(POST_NOTIFICATIONS)) return
        requestPermissions(arrayOf(POST_NOTIFICATIONS), 0)
    }
}
