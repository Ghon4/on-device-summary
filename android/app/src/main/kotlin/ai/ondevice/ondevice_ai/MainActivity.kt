package ai.ondevice.ondevice_ai

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        GenAiChannel(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }
}
