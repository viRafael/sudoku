package io.github.virafael.sudoku

import android.content.Intent
import com.google.zxing.integration.android.IntentIntegrator
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** O app com o leitor de QR, só no Sudoku Teste. */
class TesteActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        SystemChannel.register(this, flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "io.github.virafael.sudoku/teste",
        ).setMethodCallHandler { call, result ->
            if (call.method == "scanQr") scan(result) else result.notImplemented()
        }
    }

    private fun scan(result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "o leitor já está aberto", null)
            return
        }
        pending = result
        try {
            IntentIntegrator(this)
                .setDesiredBarcodeFormats(IntentIntegrator.QR_CODE)
                .setPrompt("Aponte para o QR")
                .setBeepEnabled(false)
                .setOrientationLocked(true)
                .initiateScan()
        } catch (e: RuntimeException) {
            pending = null
            result.error("scanner", e.toString(), null)
        }
    }

    @Deprecated("A biblioteca ainda usa onActivityResult")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        val scan = IntentIntegrator.parseActivityResult(requestCode, resultCode, data)
        if (scan == null) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        // Sem conteúdo: a pessoa voltou ou negou a câmera.
        pending?.success(scan.contents)
        pending = null
    }
}
