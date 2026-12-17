package com.company.kinetic

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val samsungWalletPackages = listOf(
        "com.samsung.android.spay",
        "com.samsung.android.samsungpay.gear"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.company.kinetic/payments/samsung_pay"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAvailable" -> result.success(isSamsungPayAvailable())
                "startPayment" -> result.error(
                    "samsung_pay_unavailable",
                    "Samsung Pay uses the Moyasar Flutter SDK in this build.",
                    null
                )
                else -> result.notImplemented()
            }
        }
    }

    private fun isSamsungPayAvailable(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return false
        }

        val manufacturer = Build.MANUFACTURER?.lowercase().orEmpty()
        if (!manufacturer.contains("samsung")) {
            return false
        }

        return samsungWalletPackages.any { isPackageInstalled(it) }
    }

    private fun isPackageInstalled(packageName: String): Boolean {
        return try {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, 0)
            true
        } catch (_: Exception) {
            false
        }
    }
}
