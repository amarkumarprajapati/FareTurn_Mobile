package com.busconnect.bus_connect

import android.app.Activity
import android.content.Intent
import com.google.android.gms.auth.api.identity.GetPhoneNumberHintIntentRequest
import com.google.android.gms.auth.api.identity.Identity
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var phoneHintResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bus_connect/phone_hint")
            .setMethodCallHandler { call, result ->
                if (call.method != "choosePhoneNumber") {
                    result.notImplemented()
                } else if (phoneHintResult != null) {
                    result.success(null)
                } else {
                    phoneHintResult = result
                    Identity.getSignInClient(this)
                        .getPhoneNumberHintIntent(GetPhoneNumberHintIntentRequest.builder().build())
                        .addOnSuccessListener { intent ->
                            try {
                                startIntentSenderForResult(intent.intentSender, PHONE_HINT, null, 0, 0, 0)
                            } catch (_: Exception) {
                                finishPhoneHint(null)
                            }
                        }
                        .addOnFailureListener { finishPhoneHint(null) }
                }
            }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PHONE_HINT) return
        val number = if (resultCode == Activity.RESULT_OK && data != null) {
            runCatching { Identity.getSignInClient(this).getPhoneNumberFromIntent(data) }.getOrNull()
        } else {
            null
        }
        finishPhoneHint(number)
    }

    override fun onDestroy() {
        finishPhoneHint(null)
        super.onDestroy()
    }

    private fun finishPhoneHint(number: String?) {
        val result = phoneHintResult
        phoneHintResult = null
        result?.success(number)
    }

    private companion object {
        const val PHONE_HINT = 3101
    }
}
