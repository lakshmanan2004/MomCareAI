package com.example.momcareai

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import java.io.ByteArrayOutputStream
import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "momcareai/gallery_picker"
        private const val PICK_IMAGE_REQUEST = 4102
    }

    private var pendingResult: MethodChannel.Result? = null

    private fun renderPage(bytes: ByteArray, number: Int): Map<String, Any> {
        val temp = File.createTempFile("page-", ".pdf", cacheDir)
        try {
            // Write the complete protected copy before opening PdfRenderer. The
            // previous order opened/deleted the file before writing, which made
            // rendering fail and left callers with metadata-only previews.
            FileOutputStream(temp).use { stream ->
                stream.write(bytes)
                stream.flush()
            }
            ParcelFileDescriptor.open(temp, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
                    PdfRenderer(fd).use { document ->
                        require(number in 0 until document.pageCount)
                        document.openPage(number).use { page ->
                            val scale = 1600.0 / maxOf(page.width, page.height, 1)
                            val bitmap = Bitmap.createBitmap(
                                (page.width * scale).toInt().coerceIn(1, 1600),
                                (page.height * scale).toInt().coerceIn(1, 1600),
                                Bitmap.Config.ARGB_8888
                            )
                            try {
                                bitmap.eraseColor(Color.WHITE)
                                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                val output = ByteArrayOutputStream()
                                check(bitmap.compress(Bitmap.CompressFormat.PNG, 100, output))
                                return mapOf("count" to document.pageCount, "image" to output.toByteArray())
                            } finally {
                                bitmap.recycle()
                            }
                        }
                    }
            }
        } finally {
            if (temp.exists()) temp.delete()
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "momcareai/dialer").setMethodCallHandler { call, result ->
            val raw = call.argument<String>("number")?.trim() ?: ""
            val cleaned = raw.replace(Regex("[^0-9+*#]"), "")
            if (call.method != "dial" || cleaned.isEmpty()) {
                result.success(false)
            } else {
                try {
                    val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$cleaned")).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }
        }
        MethodChannel(messenger, "momcareai/pdf", io.flutter.plugin.common.StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue()).setMethodCallHandler { call, result ->
            val bytes = call.argument<ByteArray>("bytes")
            if (call.method != "render" || bytes == null) {
                result.notImplemented()
            } else {
                try {
                    result.success(renderPage(bytes, call.argument<Int>("page") ?: 0))
                } catch (_: Exception) {
                    result.error("PDF", "Page unavailable", null)
                } finally {
                    bytes.fill(0)
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "pickImage") {
                    if (pendingResult != null) {
                        result.error("ALREADY_ACTIVE", "Gallery picker is already open", null)
                        return@setMethodCallHandler
                    }
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                        type = "image/*"
                        addCategory(Intent.CATEGORY_OPENABLE)
                    }
                    startActivityForResult(
                        Intent.createChooser(intent, "Select Profile Photo"),
                        PICK_IMAGE_REQUEST
                    )
                } else {
                    result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_IMAGE_REQUEST) return

        val result = pendingResult ?: return
        pendingResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return
        }

        val uri: Uri = data.data!!
        try {
            val tempFile = File(cacheDir, "dad_profile_${System.currentTimeMillis()}.jpg")
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(tempFile).use { output ->
                    input.copyTo(output)
                }
            }
            result.success(tempFile.absolutePath)
        } catch (e: Exception) {
            result.error("PICK_FAILED", e.message, null)
        }
    }
}
