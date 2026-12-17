package com.dukennstmich030.atlas_030

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException

/**
 * ATLAS 030 runner with a plugin-free platform bridge.
 *
 * Copied over the generated MainActivity by tool/apply_platform_bridge.py; the
 * package line is replaced with the generated one.
 */
class MainActivity : FlutterActivity() {
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sharePngBytes" -> sharePngBytes(call, result)
                    "pickJsonFileText" -> pickDocument(JSON_REQUEST, result)
                    "pickMapImageBytes" -> pickDocument(IMAGE_REQUEST, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun pickDocument(request: Int, result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("busy", null, null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = if (request == JSON_REQUEST) "application/json" else "image/*"
        }
        pendingPick = result
        try {
            startActivityForResult(intent, request)
        } catch (error: ActivityNotFoundException) {
            pendingPick = null
            result.error("no_picker", null, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != JSON_REQUEST && requestCode != IMAGE_REQUEST) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        val json = requestCode == JSON_REQUEST
        val limit = (if (json) 5 else 3) * 1024 * 1024
        Thread {
            try {
                val bytes = contentResolver.openInputStream(uri)?.use { input ->
                    val output = ByteArrayOutputStream()
                    val buffer = ByteArray(8192)
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        if (output.size() + count > limit) throw IOException("size_limit")
                        output.write(buffer, 0, count)
                    }
                    output.toByteArray()
                } ?: throw IOException("no_data")
                runOnUiThread { result.success(if (json) bytes.toString(Charsets.UTF_8) else bytes) }
            } catch (error: IOException) {
                runOnUiThread { result.error("read_failed", null, null) }
            } catch (error: SecurityException) {
                runOnUiThread { result.error("access_denied", null, null) }
            }
        }.start()
    }

    private fun sharePngBytes(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")
        if (bytes == null || bytes.isEmpty()) {
            result.error("invalid_args", "PNG bytes are missing.", null)
            return
        }
        val text = call.argument<String>("text").orEmpty()
        val fileName = sanitizeFileName(call.argument<String>("fileName"))
        try {
            val directory = File(cacheDir, SHARE_DIRECTORY).apply { mkdirs() }
            pruneStaleCards(directory)
            val file = File(directory, fileName)
            file.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(
                this,
                "${applicationContext.packageName}.fileprovider",
                file,
            )
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_TEXT, text)
                // ClipData lets the chooser forward the read grant to targets.
                clipData = ClipData.newRawUri(fileName, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(sendIntent, "ATLAS 030 Card teilen"))
            result.success(true)
        } catch (error: IOException) {
            result.error("io_error", error.message, null)
        } catch (error: IllegalArgumentException) {
            result.error("file_provider", error.message, null)
        } catch (error: ActivityNotFoundException) {
            result.error("no_share_target", error.message, null)
        }
    }

    /** Removes cards from earlier shares so the cache never grows unbounded. */
    private fun pruneStaleCards(directory: File) {
        val cutoff = System.currentTimeMillis() - STALE_AFTER_MS
        directory.listFiles()?.forEach { file ->
            if (file.isFile && file.lastModified() < cutoff) file.delete()
        }
    }

    private fun sanitizeFileName(raw: String?): String {
        val cleaned = raw.orEmpty()
            .replace(Regex("[^A-Za-z0-9._-]"), "_")
            .trim('.', '_')
        val name = cleaned.ifEmpty { "atlas030_card" }.take(80)
        return if (name.endsWith(".png", ignoreCase = true)) name else "$name.png"
    }

    private companion object {
        const val JSON_REQUEST = 3030
        const val IMAGE_REQUEST = 3031
        const val CHANNEL = "com.dukennstmich030.atlas030/platform_bridge"
        const val SHARE_DIRECTORY = "share_cards"
        const val STALE_AFTER_MS = 10 * 60 * 1000L
    }
}
