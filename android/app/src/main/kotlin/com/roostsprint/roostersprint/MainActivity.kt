package com.roostsprint.roostersprint

import android.app.Activity
import android.content.Intent
import android.database.Cursor
import android.net.Uri
import android.provider.OpenableColumns
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * MainActivity — Rooster Sprint.
 *
 * Beyond the plain FlutterActivity the shell needs a native <input type="file">
 * chooser: the WebView calls into Flutter via `roost/pick`, we open the system
 * document picker here, translate the picked content:// URIs into displayable
 * file paths (cache-copied when the provider does not expose one) and return
 * them to Dart.  The channel id is intentionally project-unique — see
 * .cursor/rules/android_gray_guide.md §"Fingerprint" for the naming rule.
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val TAG = "RoosterPick"
    }

    private val chooserChannel = "roost/pick"
    private val chooserRequestId = 4711

    private var pendingResult: MethodChannel.Result? = null
    private var multiplePicks: Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, chooserChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "pick") {
                    if (pendingResult != null) {
                        result.error("busy", "chooser already in flight", null)
                        return@setMethodCallHandler
                    }
                    pendingResult = result
                    val multiple = call.argument<Boolean>("multiple") ?: false
                    val types = call.argument<List<String>>("mimeTypes") ?: emptyList()
                    multiplePicks = multiple
                    launchChooser(types, multiple)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun launchChooser(mimeTypes: List<String>, multiple: Boolean) {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = if (mimeTypes.size == 1) mimeTypes.first() else "*/*"
            if (mimeTypes.size > 1) {
                putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes.toTypedArray())
            }
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple)
        }
        try {
            startActivityForResult(intent, chooserRequestId)
        } catch (_: Throwable) {
            pendingResult?.success(emptyList<String>())
            pendingResult = null
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != chooserRequestId) return

        val result = pendingResult ?: return
        pendingResult = null

        if (resultCode != Activity.RESULT_OK || data == null) {
            Log.d(TAG, "picker cancelled or empty result")
            result.success(emptyList<String>())
            return
        }

        val picked = mutableListOf<Uri>()
        val clip = data.clipData
        if (multiplePicks && clip != null) {
            for (i in 0 until clip.itemCount) {
                picked.add(clip.getItemAt(i).uri)
            }
        } else {
            data.data?.let { picked.add(it) }
        }
        Log.d(TAG, "picker returned ${picked.size} URI(s): $picked")

        val fileUris = picked.mapNotNull { copyToCacheAsFileUri(it) }
        Log.d(TAG, "handing ${fileUris.size} file:// URI(s) back to WebView: $fileUris")
        result.success(fileUris)
    }

    /**
     * Copy the pick into the app's cache dir and return a `file://` URI.
     *
     * ⚠️ The WebView chromium bridge calls `Uri.parse(path)` on whatever
     * we return here.  A bare filesystem path parses to `Uri(scheme=null,
     * …)` which chromium rejects with a silent upload failure — the site's
     * <input type="file"> shows the file name but never receives a blob.
     * We MUST prefix with `file://` to survive `Uri.parse` unchanged.
     */
    private fun copyToCacheAsFileUri(uri: Uri): String? {
        return try {
            val displayName = queryName(uri) ?: "upload_${System.currentTimeMillis()}"
            val safeName = displayName.replace(Regex("[/\\\\:*?\"<>|]"), "_")
            val out = java.io.File(cacheDir, safeName)
            contentResolver.openInputStream(uri)?.use { input ->
                out.outputStream().use { output -> input.copyTo(output) }
            }
            Uri.fromFile(out).toString()
        } catch (t: Throwable) {
            Log.w(TAG, "copyToCacheAsFileUri failed for $uri", t)
            null
        }
    }

    private fun queryName(uri: Uri): String? {
        var name: String? = null
        var cursor: Cursor? = null
        try {
            cursor = contentResolver.query(uri, null, null, null, null)
            if (cursor != null && cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) name = cursor.getString(idx)
            }
        } catch (_: Throwable) {
        } finally {
            cursor?.close()
        }
        return name
    }
}
