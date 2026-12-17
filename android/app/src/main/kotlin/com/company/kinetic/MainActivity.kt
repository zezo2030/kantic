package com.company.kinetic

import android.os.Build
import com.android.installreferrer.api.InstallReferrerClient
import com.android.installreferrer.api.InstallReferrerStateListener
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

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.company.kinetic/install_referrer"
        ).setMethodCallHandler { call, result ->
            if (call.method == "get") readInstallReferrer(result) else result.notImplemented()
        }
    }

    /** The `referrer` of the Play link this install came from (WhatsApp campaign links). */
    private fun readInstallReferrer(result: MethodChannel.Result) {
        val client = InstallReferrerClient.newBuilder(this).build()
        // Play may call back more than once; a channel result answers only once.
        var answered = false
        fun answer(reply: () -> Unit) {
            if (answered) return
            answered = true
            reply()
        }
        try {
            client.startConnection(object : InstallReferrerStateListener {
                override fun onInstallReferrerSetupFinished(code: Int) = runOnUiThread {
                    answer {
                        try {
                            when (code) {
                                InstallReferrerClient.InstallReferrerResponse.OK ->
                                    result.success(client.installReferrer.installReferrer)
                                // This device's Play never has one: don't ask again.
                                InstallReferrerClient.InstallReferrerResponse.FEATURE_NOT_SUPPORTED ->
                                    result.success(null)
                                else -> result.error("referrer_unavailable", "code $code", null)
                            }
                        } catch (e: Exception) {
                            result.error("referrer_unavailable", e.message, null)
                        } finally {
                            client.endConnection()
                        }
                    }
                }

                override fun onInstallReferrerServiceDisconnected() = runOnUiThread {
                    answer { result.error("referrer_unavailable", "disconnected", null) }
                }
            })
        } catch (e: Exception) {
            answer { result.error("referrer_unavailable", e.message, null) }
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
