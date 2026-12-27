package io.github.virafael.sudoku

import android.app.Activity
import android.content.Intent
import com.google.zxing.client.android.Intents
import com.google.zxing.integration.android.IntentIntegrator
import io.flutter.plugin.common.MethodChannel

/** Abre a câmera e devolve o texto do QR, ou nulo se a pessoa voltar. */
class QrScanner(private val activity: Activity) {
    private var pending: MethodChannel.Result? = null

    fun scan(prompt: String?, result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", "o leitor já está aberto", null)
            return
        }
        pending = result
        try {
            IntentIntegrator(activity)
                .setCaptureActivity(ScanActivity::class.java)
                .setDesiredBarcodeFormats(IntentIntegrator.QR_CODE)
                .setPrompt(prompt ?: "")
                .setBeepEnabled(false)
                .setOrientationLocked(true)
                // Quem nega a câmera volta ao app, que oferece o código de texto.
                .addExtra(Intents.Scan.SHOW_MISSING_CAMERA_PERMISSION_DIALOG, false)
                .initiateScan()
        } catch (e: RuntimeException) {
            pending = null
            result.error("scanner", e.toString(), null)
        }
    }

    /** Falso se o resultado não é do leitor. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        val scan = IntentIntegrator.parseActivityResult(requestCode, resultCode, data)
            ?: return false
        val result = pending
        pending = null
        if (data?.getBooleanExtra(Intents.Scan.MISSING_CAMERA_PERMISSION, false) == true) {
            result?.error("denied", "sem permissão da câmera", null)
        } else {
            result?.success(scan.contents)
        }
        return true
    }
}
