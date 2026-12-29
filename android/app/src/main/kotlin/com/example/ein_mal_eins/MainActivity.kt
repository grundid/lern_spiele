package com.example.ein_mal_eins

import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Hält den Bildschirm beim Training an (wie ScreenAwake auf iOS).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lernspiele/wach")
            .setMethodCallHandler { call, result ->
                if (call.method != "hold") {
                    result.notImplemented()
                } else {
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                    result.success(null)
                }
            }
    }
}
