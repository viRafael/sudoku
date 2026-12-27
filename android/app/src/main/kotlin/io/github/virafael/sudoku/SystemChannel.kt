package io.github.virafael.sudoku

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.SystemClock
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Relógios do aparelho, envio de texto e leitor de QR, para o duelo. */
object SystemChannel {
    fun register(activity: Activity, engine: FlutterEngine, scanner: QrScanner) {
        MethodChannel(
            engine.dartExecutor.binaryMessenger,
            "io.github.virafael.sudoku/system",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "bootClock" -> result.success(
                    mapOf(
                        "wallMs" to System.currentTimeMillis(),
                        // Conta também o tempo com o aparelho dormindo.
                        "bootMs" to SystemClock.elapsedRealtime(),
                        "bootCount" to Settings.Global.getInt(
                            activity.contentResolver,
                            Settings.Global.BOOT_COUNT,
                            0,
                        ).toLong(),
                    ),
                )
                "shareText" -> try {
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                    activity.startActivity(Intent.createChooser(send, null))
                    result.success(null)
                } catch (e: ActivityNotFoundException) {
                    result.error("share", e.message, null)
                }
                "scanQr" -> scanner.scan(call.arguments as? String, result)
                else -> result.notImplemented()
            }
        }
    }
}
