package io.github.virafael.sudoku

import com.journeyapps.barcodescanner.CaptureActivity
import com.journeyapps.barcodescanner.DecoratedBarcodeView

/**
 * A câmera do leitor de QR. Os quadros são lidos na memória e descartados: nada
 * é salvo nem enviado.
 */
class ScanActivity : CaptureActivity() {
    override fun initializeContent(): DecoratedBarcodeView {
        val view = super.initializeContent()
        // A biblioteca é anterior às telas até a borda: sem isto, o texto fica
        // embaixo dos botões do Android.
        view.setOnApplyWindowInsetsListener { _, insets ->
            @Suppress("DEPRECATION")
            view.statusView?.translationY = -insets.systemWindowInsetBottom.toFloat()
            insets
        }
        return view
    }
}
