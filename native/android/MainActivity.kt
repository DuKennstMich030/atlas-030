package com.dukennstmich030.atlas_030

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/**
 * ATLAS 030 runner with a plugin-free share bridge.
 *
 * Copied over the generated MainActivity by tool/apply_platform_bridge.py; the
 * package line is replaced with the generated one.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sharePngBytes" -> sharePngBytes(call, result)
                    else -> result.notImplemented()
                }
            }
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
        const val CHANNEL = "com.dukennstmich030.atlas030/platform_bridge"
        const val SHARE_DIRECTORY = "share_cards"
        const val STALE_AFTER_MS = 10 * 60 * 1000L
    }
}
