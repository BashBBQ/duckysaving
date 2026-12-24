package io.github.bashbbq.duckysaving

import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var notifiche: CanaleNotifiche? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // FLAG_SECURE solo mentre è aperto un budget con password: niente
        // anteprima nelle app recenti né screenshot con gli importi.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "io.github.bashbbq.duckysaving/schermo"
        ).setMethodCallHandler { call, result ->
            if (call.method == "protetto") {
                if (call.arguments == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "io.github.bashbbq.duckysaving/impronta"
        ).setMethodCallHandler(SbloccoImpronta(this))
        notifiche = CanaleNotifiche(this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "io.github.bashbbq.duckysaving/notifiche"
        ).setMethodCallHandler(notifiche)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray
    ) {
        if (notifiche?.permessoDeciso(requestCode) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
