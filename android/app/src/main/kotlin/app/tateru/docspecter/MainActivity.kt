package app.tateru.docspecter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        LiteRtLmPlugin.register(flutterEngine.dartExecutor.binaryMessenger, this)
    }
}
