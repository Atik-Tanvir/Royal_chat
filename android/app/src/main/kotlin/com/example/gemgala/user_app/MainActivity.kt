package com.example.gemgala.user_app

import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity: FlutterActivity() {
    companion object {
        private const val SECURITY_CHANNEL = "com.royalchat.security/device"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SECURITY_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getDeviceFingerprint" -> {
                    result.success(collectDeviceFingerprint())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun collectDeviceFingerprint(): Map<String, Any> {
        val model = Build.MODEL ?: ""
        val manufacturer = Build.MANUFACTURER ?: ""
        val brand = Build.BRAND ?: ""
        val hardware = Build.HARDWARE ?: ""
        val product = Build.PRODUCT ?: ""
        val tags = Build.TAGS ?: ""
        val fingerprint = Build.FINGERPRINT ?: ""
        val osVersion = Build.VERSION.RELEASE ?: ""
        val sdkInt = Build.VERSION.SDK_INT

        val androidId = try {
            Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID) ?: ""
        } catch (_: Exception) {
            ""
        }

        val isEmulator = checkIsEmulator(
            fingerprint = fingerprint,
            model = model,
            manufacturer = manufacturer,
            hardware = hardware,
            product = product
        )

        val isRooted = checkIsRooted(tags)

        return mapOf(
            "androidId" to androidId,
            "model" to model,
            "manufacturer" to manufacturer,
            "brand" to brand,
            "hardware" to hardware,
            "product" to product,
            "tags" to tags,
            "fingerprint" to fingerprint,
            "osVersion" to osVersion,
            "sdkInt" to sdkInt,
            "isEmulator" to isEmulator,
            "isRooted" to isRooted
        )
    }

    private fun checkIsEmulator(
        fingerprint: String,
        model: String,
        manufacturer: String,
        hardware: String,
        product: String
    ): Boolean {
        val fp = fingerprint.lowercase()
        val m = model.lowercase()
        val mfg = manufacturer.lowercase()
        val hw = hardware.lowercase()
        val prod = product.lowercase()

        return fp.startsWith("generic") ||
            fp.startsWith("unknown") ||
            fp.contains("vbox") ||
            fp.contains("sdk_gphone") ||
            fp.contains("test-keys") ||
            m.contains("google_sdk") ||
            m.contains("emulator") ||
            m.contains("android sdk built for x86") ||
            mfg.contains("genymotion") ||
            hw.contains("goldfish") ||
            hw.contains("ranchu") ||
            hw.contains("vbox86") ||
            prod.contains("sdk") ||
            prod.contains("emulator") ||
            prod.contains("simulator")
    }

    private fun checkIsRooted(tags: String): Boolean {
        if (tags.contains("test-keys")) {
            return true
        }
        val suLocations = listOf(
            "/system/bin/su",
            "/system/xbin/su",
            "/sbin/su",
            "/su/bin/su",
            "/data/local/su",
            "/system/app/Superuser.apk",
            "/system/app/Magisk.apk"
        )
        for (path in suLocations) {
            try {
                if (File(path).exists()) {
                    return true
                }
            } catch (_: Exception) {
                // Ignore permission-restricted paths
            }
        }
        return false
    }
}
