package com.busconnect.bus_connect

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import com.google.android.gms.auth.api.identity.GetPhoneNumberHintIntentRequest
import com.google.android.gms.auth.api.identity.Identity
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.RGBLuminanceSource
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.qrcode.QRCodeReader
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var phoneHintResult: MethodChannel.Result? = null
    private var qrImportResult: MethodChannel.Result? = null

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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "bus_connect/upi")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveQr" -> saveUpiQr(call.argument<ByteArray>("png"), result)
                    "importQr" -> selectUpiQr(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun selectUpiQr(result: MethodChannel.Result) {
        if (qrImportResult != null) {
            result.error("qr_import_busy", "A QR image is already being opened.", null)
            return
        }
        qrImportResult = result
        val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
        }
        try {
            startActivityForResult(picker, UPI_QR_IMPORT)
        } catch (_: ActivityNotFoundException) {
            qrImportResult = null
            result.error("qr_picker_unavailable", "Could not open the image picker.", null)
        }
    }

    private fun decodeUpiQr(image: Uri): String {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        checkNotNull(contentResolver.openInputStream(image)).use {
            BitmapFactory.decodeStream(it, null, bounds)
        }
        check(bounds.outWidth > 0 && bounds.outHeight > 0)
        val options = BitmapFactory.Options()
        while (maxOf(bounds.outWidth, bounds.outHeight) / options.inSampleSize.coerceAtLeast(1) > 2048) {
            options.inSampleSize = options.inSampleSize.coerceAtLeast(1) * 2
        }
        val bitmap = checkNotNull(contentResolver.openInputStream(image)?.use {
            BitmapFactory.decodeStream(it, null, options)
        })
        try {
            val pixels = IntArray(bitmap.width * bitmap.height)
            bitmap.getPixels(pixels, 0, bitmap.width, 0, 0, bitmap.width, bitmap.height)
            val source = RGBLuminanceSource(bitmap.width, bitmap.height, pixels)
            val code = QRCodeReader().decode(
                BinaryBitmap(HybridBinarizer(source)),
                mapOf(DecodeHintType.TRY_HARDER to true),
            )
            return code.text
        } finally {
            bitmap.recycle()
        }
    }

    private fun saveUpiQr(png: ByteArray?, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || png == null || png.isEmpty()) {
            result.error("qr_save_unavailable", "Could not save the QR image.", null)
            return
        }
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "FareTurn-UPI-${System.currentTimeMillis()}.png")
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/FareTurn")
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }
        val resolver = contentResolver
        var image: Uri? = null
        try {
            val collection = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
            val destination = checkNotNull(resolver.insert(collection, values))
            image = destination
            checkNotNull(resolver.openOutputStream(destination)).use { it.write(png) }
            val published = ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }
            check(resolver.update(destination, published, null, null) == 1)
            result.success(null)
        } catch (_: Exception) {
            image?.let { runCatching { resolver.delete(it, null, null) } }
            result.error("qr_save_failed", "Could not save the QR image.", null)
        }
    }


    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == UPI_QR_IMPORT) {
            val result = qrImportResult ?: return
            val image = data?.data
            if (resultCode != Activity.RESULT_OK || image == null) {
                qrImportResult = null
                result.success(null)
                return
            }
            Thread {
                val decoded = runCatching { decodeUpiQr(image) }
                runOnUiThread {
                    if (qrImportResult !== result) return@runOnUiThread
                    qrImportResult = null
                    decoded.fold(
                        onSuccess = { result.success(it) },
                        onFailure = { result.error("qr_unreadable", "Could not read the QR code. Try a clear UPI QR image.", null) },
                    )
                }
            }.start()
            return
        }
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
        qrImportResult?.success(null)
        qrImportResult = null
        super.onDestroy()
    }

    private fun finishPhoneHint(number: String?) {
        val result = phoneHintResult
        phoneHintResult = null
        result?.success(number)
    }

    private companion object {
        const val PHONE_HINT = 3101
        const val UPI_QR_IMPORT = 3103
    }
}
