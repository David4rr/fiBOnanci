package com.fibonanci.app.fibonanci_app

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.file.Files
import java.util.concurrent.atomic.AtomicBoolean

class SmartInputHelper(private val activity: Activity) {
    companion object {
        const val AUDIO_PERM_REQUEST_CODE = 9402
        private const val TAG = "SmartInputHelper"
        private const val MAX_OCR_IMAGE_BYTES = 20L * 1024L * 1024L
    }

    private var channel: MethodChannel? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var pendingLocale: String? = null

    fun attachChannel(methodChannel: MethodChannel) {
        channel = methodChannel
    }

    fun startHeadlessListening(locale: String, result: MethodChannel.Result) {
        val cleanLocale = locale.trim()
        if (cleanLocale.isEmpty()) {
            result.error("INVALID_LOCALE", "Locale is required", null)
            return
        }
        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
            result.success("UNAVAILABLE")
            return
        }
        val granted = ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            pendingLocale = cleanLocale
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                AUDIO_PERM_REQUEST_CODE
            )
            result.success("PERMISSION_REQUESTED")
            return
        }
        if (beginListeningInternal(cleanLocale)) {
            result.success("STARTED")
        } else {
            result.error("SPEECH_START_FAILED", "Failed to start speech recognizer", null)
        }
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != AUDIO_PERM_REQUEST_CODE) return false
        val locale = pendingLocale?.trim()
        pendingLocale = null
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            if (locale.isNullOrEmpty()) {
                channel?.invokeMethod(
                    "onSpeechEvent",
                    mapOf("type" to "error", "reason" to "missing_locale")
                )
            } else {
                beginListeningInternal(locale)
            }
        } else {
            channel?.invokeMethod(
                "onSpeechEvent",
                mapOf("type" to "error", "reason" to "permission_denied")
            )
        }
        return true
    }

    private fun beginListeningInternal(locale: String): Boolean {
        return try {
            speechRecognizer?.destroy()
            val recognizer = SpeechRecognizer.createSpeechRecognizer(activity)
            speechRecognizer = recognizer
            recognizer.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    channel?.invokeMethod("onSpeechEvent", mapOf("type" to "ready"))
                }
                override fun onBeginningOfSpeech() {
                    channel?.invokeMethod("onSpeechEvent", mapOf("type" to "speaking"))
                }
                override fun onRmsChanged(rmsdB: Float) {
                    channel?.invokeMethod("onSpeechEvent", mapOf("type" to "rms", "rms" to rmsdB.toDouble()))
                }
                override fun onBufferReceived(buffer: ByteArray?) {}
                override fun onEndOfSpeech() {
                    channel?.invokeMethod("onSpeechEvent", mapOf("type" to "processing"))
                }
                override fun onError(error: Int) {
                    channel?.invokeMethod("onSpeechEvent", mapOf("type" to "error", "code" to error))
                }
                override fun onResults(results: Bundle?) {
                    val text = results
                        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull()
                        ?.trim() ?: ""
                    channel?.invokeMethod("onSpeechEvent", mapOf("type" to "final", "text" to text))
                }
                override fun onPartialResults(partialResults: Bundle?) {
                    val text = partialResults
                        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull()
                        ?.trim() ?: ""
                    if (text.isNotEmpty()) {
                        channel?.invokeMethod("onSpeechEvent", mapOf("type" to "partial", "text" to text))
                    }
                }
                override fun onEvent(eventType: Int, params: Bundle?) {}
            })
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            }
            recognizer.startListening(intent)
            true
        } catch (e: Exception) {
            Log.w(TAG, "beginListeningInternal failed: ${e.javaClass.simpleName}")
            runCatching { speechRecognizer?.destroy() }
            speechRecognizer = null
            channel?.invokeMethod("onSpeechEvent", mapOf("type" to "unavailable"))
            false
        }
    }

    fun stopHeadlessListening(result: MethodChannel.Result) {
        try {
            speechRecognizer?.stopListening()
        } catch (e: Exception) {
            Log.w(TAG, "stopHeadlessListening failed: ${e.javaClass.simpleName}")
        }
        result.success(true)
    }

    fun cancelHeadlessListening(result: MethodChannel.Result) {
        try {
            speechRecognizer?.cancel()
            speechRecognizer?.destroy()
            speechRecognizer = null
        } catch (e: Exception) {
            Log.w(TAG, "cancelHeadlessListening failed: ${e.javaClass.simpleName}")
            speechRecognizer = null
        }
        result.success(true)
    }

    fun dispose() {
        try {
            speechRecognizer?.destroy()
        } catch (e: Exception) {
            Log.w(TAG, "dispose failed: ${e.javaClass.simpleName}")
        } finally {
            speechRecognizer = null
        }
    }

    fun recognizeImageText(path: String, result: MethodChannel.Result) {
        val replied = AtomicBoolean(false)
        fun replySuccess(value: String?) {
            if (replied.compareAndSet(false, true)) result.success(value)
        }
        fun replyError(code: String, message: String) {
            if (replied.compareAndSet(false, true)) result.error(code, message, null)
        }

        var recognizer: com.google.mlkit.vision.text.TextRecognizer? = null
        try {
            val cleanPath = path.trim()
            if (cleanPath.isEmpty() || cleanPath.indexOf('\u0000') >= 0) {
                replyError("OCR_INVALID_PATH", "Image path is invalid")
                return
            }
            val file = File(cleanPath)
            val filePath = file.toPath()
            if (!Files.exists(filePath)) {
                replyError("OCR_NOT_FOUND", "Image file not found")
                return
            }
            if (Files.isSymbolicLink(filePath)) {
                replyError("OCR_INVALID_PATH", "Symbolic links are not permitted")
                return
            }
            val canonical = file.canonicalFile
            if (!canonical.isFile || !isWithinApprovedDirs(canonical)) {
                replyError("OCR_INVALID_PATH", "Image file outside approved directories")
                return
            }
            val sizeBytes = canonical.length()
            if (sizeBytes <= 0L || sizeBytes > MAX_OCR_IMAGE_BYTES) {
                replyError("OCR_FILE_SIZE", "Image file exceeds allowed size bounds")
                return
            }

            val image = InputImage.fromFilePath(activity, Uri.fromFile(canonical))
            val client = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            recognizer = client
            val task = try {
                client.process(image)
            } catch (e: Exception) {
                client.close()
                recognizer = null
                throw e
            }
            task
                .addOnSuccessListener { visionText ->
                    replySuccess(reconstructSpatialLines(visionText))
                }
                .addOnFailureListener { e ->
                    Log.w(TAG, "OCR failed: ${e.javaClass.simpleName}")
                    replyError("OCR_ERROR", e.javaClass.simpleName)
                }
                .addOnCanceledListener {
                    replyError("OCR_CANCELED", "OCR recognition was canceled")
                }
                .addOnCompleteListener {
                    runCatching { client.close() }
                }
        } catch (e: Exception) {
            runCatching { recognizer?.close() }
            Log.w(TAG, "recognizeImageText error: ${e.javaClass.simpleName}")
            replyError("OCR_ERROR", e.javaClass.simpleName)
        }
    }

    private fun isWithinApprovedDirs(canonicalFile: File): Boolean {
        val targetPath = canonicalFile.toPath()
        val roots = listOfNotNull(
            activity.cacheDir,
            activity.filesDir,
            activity.externalCacheDir,
            activity.getExternalFilesDir(null)
        )
        return roots.any { root ->
            val canonRoot = runCatching { root.canonicalFile.toPath() }.getOrNull()
            canonRoot != null && targetPath.startsWith(canonRoot)
        }
    }

    private fun reconstructSpatialLines(visionText: com.google.mlkit.vision.text.Text): String? {
        val items = visionText.textBlocks
            .flatMap { it.lines }
            .mapNotNull { line ->
                val box = line.boundingBox ?: return@mapNotNull null
                val text = line.text.trim()
                if (text.isEmpty()) null else Triple(box, box.centerY().toFloat(), text)
            }
            .sortedBy { it.second }

        if (items.isEmpty()) return null

        val rows = mutableListOf<MutableList<Triple<android.graphics.Rect, Float, String>>>()
        for (item in items) {
            val lastRow = rows.lastOrNull()
            if (lastRow == null) {
                rows.add(mutableListOf(item))
            } else {
                val avgY = lastRow.map { it.second }.average().toFloat()
                val avgH = lastRow.map { maxOf(1, it.first.height()) }.average().toFloat()
                val tolerance = maxOf(8f, avgH * 0.55f)
                if (kotlin.math.abs(item.second - avgY) <= tolerance) {
                    lastRow.add(item)
                } else {
                    rows.add(mutableListOf(item))
                }
            }
        }

        val reconstructed = rows.joinToString("\n") { row ->
            row.sortedBy { it.first.left }.joinToString("   ") { it.third }
        }.trim()
        return reconstructed.ifEmpty { null }
    }
}
