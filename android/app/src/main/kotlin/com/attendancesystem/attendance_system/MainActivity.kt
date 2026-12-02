package com.attendancesystem.attendance_system

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val documentIo = Executors.newSingleThreadExecutor()
    private var saveRequest: Pair<ByteArray, MethodChannel.Result>? = null
    private val saveDocumentRequestCode = 6112

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "attendance/portal_documents")
            .setMethodCallHandler { call, result ->
                val bytes = call.argument<ByteArray>("bytes")
                if (bytes == null || bytes.isEmpty()) {
                    result.error("missing_document", "The attachment is empty.", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "preview" -> documentIo.execute {
                        try {
                            val image = renderPage(bytes, call.argument<Int>("page") ?: 0)
                            runOnUiThread { result.success(image) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("preview_failed", e.localizedMessage, null) }
                        }
                    }
                    "save" -> {
                        if (saveRequest != null) {
                            result.error("save_in_progress", "A document picker is already open.", null)
                            return@setMethodCallHandler
                        }
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/pdf"
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("name") ?: "Attachment.pdf")
                        }
                        saveRequest = bytes to result
                        try {
                            startActivityForResult(intent, saveDocumentRequestCode)
                        } catch (e: Exception) {
                            saveRequest = null
                            result.error("picker_failed", e.localizedMessage, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun renderPage(bytes: ByteArray, pageIndex: Int): Map<String, Any> {
        val source = File.createTempFile("portal-preview-", ".pdf", cacheDir)
        try {
            source.writeBytes(bytes)
            ParcelFileDescriptor.open(source, ParcelFileDescriptor.MODE_READ_ONLY).use { input ->
                PdfRenderer(input).use { pdf ->
                    pdf.openPage(pageIndex).use { page ->
                        val scale = minOf(1_600.0 / page.width, 2_200.0 / page.height)
                        val width = maxOf(1, (page.width * scale).toInt())
                        val height = maxOf(1, (page.height * scale).toInt())
                        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
                        try {
                            bitmap.eraseColor(Color.WHITE)
                            page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                            return ByteArrayOutputStream().use { output ->
                                bitmap.compress(Bitmap.CompressFormat.PNG, 100, output)
                                mapOf("image" to output.toByteArray(), "pages" to pdf.pageCount)
                            }
                        } finally {
                            bitmap.recycle()
                        }
                    }
                }
            }
        } finally {
            source.delete()
        }
    }

    @Deprecated("Android document picker callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != saveDocumentRequestCode) return
        val (bytes, result) = saveRequest ?: return
        saveRequest = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(false)
            return
        }
        documentIo.execute {
            try {
                contentResolver.openOutputStream(uri, "wt")?.use { it.write(bytes) }
                    ?: throw IOException("The selected destination could not be opened.")
                runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                runOnUiThread { result.error("save_failed", e.localizedMessage, null) }
            }
        }
    }

    override fun onDestroy() {
        documentIo.shutdown()
        super.onDestroy()
    }
}

