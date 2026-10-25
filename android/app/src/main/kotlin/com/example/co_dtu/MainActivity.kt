package com.example.co_dtu

import android.content.pm.PackageManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.cogo.anticheat/mock_location"

    private val fakeGpsPackages = listOf(
        "com.lexa.fakegps",
        "com.theappninjas.fakegpsjoystick",
        "com.eclipsim.gpsstatus2",
        "com.incorporateapps.fakegps.fre",
        "com.lsu.fakegps",
        "com.flick.fakegps"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkFakeGpsApps" -> {
                    result.success(isFakeGpsAppInstalled())
                }
                "isDeveloperOptionsEnabled" -> {
                    result.success(isDevOptionsEnabled())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isFakeGpsAppInstalled(): Boolean {
        val pm = packageManager
        for (packageName in fakeGpsPackages) {
            try {
                pm.getPackageInfo(packageName, PackageManager.GET_ACTIVITIES)
                return true
            } catch (e: PackageManager.NameNotFoundException) {
            }
        }
        return false
    }

    // Kiểm tra cài đặt Chế độ nhà phát triển trên thiết bị Android
    private fun isDevOptionsEnabled(): Boolean {
        return try {
            val devOptions = Settings.Global.getInt(
                contentResolver,
                Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0
            )
            devOptions != 0
        } catch (e: Exception) {
            false
        }
    }
}