package com.GoSoftware.coinly

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var widgetChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ReceiptOcr.register(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        // A small bridge for the home-screen widgets (see CoinlyWidgets.kt and
        // lib/src/home_widgets.dart) instead of a heavy third-party plugin.
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CoinlyWidgets.CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        @Suppress("UNCHECKED_CAST")
                        val values = call.arguments as? Map<String, String> ?: emptyMap()
                        CoinlyWidgets.save(this@MainActivity, values)
                        CoinlyWidgets.refreshAll(this@MainActivity)
                        result.success(true)
                    }
                    "initialLink" -> result.success(CoinlyWidgets.linkFrom(intent))
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        CoinlyWidgets.linkFrom(intent)?.let { widgetChannel?.invokeMethod("link", it) }
    }
}
