package rw.mobi.app

import android.app.Activity
import android.content.Intent
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var contactResult: MethodChannel.Result? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 7421) return
        val pending = contactResult ?: return
        contactResult = null
        if (resultCode != Activity.RESULT_OK) {
            pending.success(null)
            return
        }
        val selected = data?.data
        if (selected?.scheme != "content" || selected.authority != "com.android.contacts") {
            pending.error("CONTACT_UNAVAILABLE", null, null)
            return
        }
        try {
            val chosen = contentResolver.query(selected, arrayOf(Phone.DISPLAY_NAME, Phone.NUMBER), null, null, null)?.use {
                if (it.moveToFirst()) mapOf("name" to (it.getString(0) ?: "").take(160), "number" to (it.getString(1) ?: "").take(80)) else null
            }
            if (chosen == null) pending.error("CONTACT_UNAVAILABLE", null, null) else pending.success(chosen)
        } catch (_: RuntimeException) {
            pending.error("CONTACT_UNAVAILABLE", null, null)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        contactResult?.success(null)
        contactResult = null
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mobio.utility/biopay").setMethodCallHandler(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mobio.utility/biopay")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickPhone" -> {
                        if (contactResult != null) {
                            result.error("CONTACT_PICKER_BUSY", null, null)
                            return@setMethodCallHandler
                        }
                        contactResult = result
                        try {
                            // The picker grants temporary access to the selected row only.
                            @Suppress("DEPRECATION")
                            startActivityForResult(Intent(Intent.ACTION_PICK).setType(Phone.CONTENT_TYPE), 7421)
                        } catch (_: RuntimeException) {
                            contactResult = null
                            result.error("CONTACT_UNAVAILABLE", null, null)
                        }
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text")
                        if (text.isNullOrBlank() || text.length > 1600) {
                            result.error("INVALID_SHARE", null, null)
                            return@setMethodCallHandler
                        }
                        val share = Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text)
                        try {
                            startActivity(Intent.createChooser(share, null))
                            result.success(true)
                        } catch (_: RuntimeException) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mobio.utility/dialer")
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val code = call.argument<String>("code")
                if (code == null || code.length > 48 || !Regex("""^(?:\*[0-9]+(?:\*[0-9]+)*|#[0-9]{3,6}(?:\*[0-9]+)*)#$""").matches(code)) {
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
