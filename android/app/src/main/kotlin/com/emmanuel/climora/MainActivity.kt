package com.emmanuel.climora

import android.app.UiModeManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "climora/launch_theme")
            .setMethodCallHandler { call, result ->
                if (call.method == "set") {
                    setLaunchTheme(call.arguments as Boolean?)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /**
     * Android draws the launch screen before the app runs, in the mode it keeps for
     * the app. Older versions can't keep one, and follow the phone.
     */
    private fun setLaunchTheme(isNight: Boolean?) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        getSystemService(UiModeManager::class.java).setApplicationNightMode(
            when (isNight) {
                true -> UiModeManager.MODE_NIGHT_YES
                false -> UiModeManager.MODE_NIGHT_NO
                // For an app, this means the same as the phone.
                null -> UiModeManager.MODE_NIGHT_AUTO
            }
        )
    }
}
