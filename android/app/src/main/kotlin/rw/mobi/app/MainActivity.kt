package rw.mobi.app

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mobio.utility/dialer")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val code = call.argument<String>("code")
                if (code == null || code.length > 48 || !Regex("""^(?:\*[0-9]+(?:\*[0-9]+)*|#[0-9]{3,6})#$""").matches(code)) {
                    result.error("INVALID_USSD", "A numeric operator code is required.", null)
                    return@setMethodCallHandler
                }
                try {
                    // Never sends USSD directly. The user must take action in their dialer.
                    startActivity(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", code, null)))
                    result.success(true)
                } catch (_: android.content.ActivityNotFoundException) {
                    result.success(false)
                } catch (_: SecurityException) {
                    result.success(false)
                }
            }
    }
}
