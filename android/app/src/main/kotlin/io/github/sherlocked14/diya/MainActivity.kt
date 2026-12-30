package io.github.sherlocked14.diya

import android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "io.github.sherlocked14.diya/screen")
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
    }
}
