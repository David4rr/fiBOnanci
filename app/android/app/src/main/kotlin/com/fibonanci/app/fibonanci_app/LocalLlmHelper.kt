package com.fibonanci.app.fibonanci_app

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.google.mediapipe.tasks.genai.llminference.LlmInference
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.file.Files
import java.util.concurrent.CancellationException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.Future
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference

class LocalLlmHelper(private val context: Context) {
    companion object {
        private const val TAG = "LocalLlmHelper"
        private const val MIN_TOKENS = 64
        private const val MAX_TOKENS = 2048
        private const val MAX_PROMPT_CHARS = 32 * 1024
        private const val MAX_MODEL_BYTES = 4L * 1024L * 1024L * 1024L
        private const val STREAM_TIMEOUT_SECONDS = 180L
        private val ALLOWED_EXTENSIONS = setOf("task", "bin")
    }

    private class StreamSession(val sink: EventChannel.EventSink) {
        val active = AtomicBoolean(true)
        val terminated = AtomicBoolean(false)
        @Volatile var future: Future<*>? = null
    }

    private val executor: ExecutorService = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "fibonanci-local-llm").apply { isDaemon = true }
    }
    private val mainHandler = Handler(Looper.getMainLooper())
    private val closed = AtomicBoolean(false)
    private val activeSession = AtomicReference<StreamSession?>(null)

    private var cachedPath: String? = null
    private var cachedMaxTokens: Int = 256
    private var llmInference: LlmInference? = null

    private fun resolveValidatedModel(modelPath: String): File? {
        val cleanPath = modelPath.trim()
        if (cleanPath.isEmpty() || cleanPath.indexOf('\u0000') >= 0) return null
        return try {
            val file = File(cleanPath)
            val path = file.toPath()
            if (!Files.exists(path) || Files.isSymbolicLink(path)) return null
            val modelsRoot = File(context.dataDir, "app_flutter/llm_models")
            val rootPath = modelsRoot.toPath()
            if (!Files.exists(rootPath) || Files.isSymbolicLink(rootPath)) return null
            val canonRoot = modelsRoot.canonicalFile.toPath()
            val canonical = file.canonicalFile
            if (!canonical.isFile || !canonical.toPath().startsWith(canonRoot)) return null
            if (canonical.extension.lowercase() !in ALLOWED_EXTENSIONS) return null
            val sizeBytes = canonical.length()
            if (sizeBytes <= 0L || sizeBytes > MAX_MODEL_BYTES) return null
            canonical
        } catch (e: Exception) {
            Log.w(TAG, "Model validation failed: ${e.javaClass.simpleName}")
            null
        }
    }

    private fun clampTokens(raw: Int): Int = raw.coerceIn(MIN_TOKENS, MAX_TOKENS)

    private fun ensureInference(canonicalPath: String, maxTokens: Int): LlmInference {
        val clamped = clampTokens(maxTokens)
        val existing = llmInference
        if (existing != null && cachedPath == canonicalPath && cachedMaxTokens == clamped) {
            return existing
        }
        releaseInference()
        val options = LlmInference.LlmInferenceOptions.builder()
            .setModelPath(canonicalPath)
            .setMaxTokens(clamped)
            .build()
        val created = LlmInference.createFromOptions(context, options)
        llmInference = created
        cachedPath = canonicalPath
        cachedMaxTokens = clamped
        return created
    }

    private fun releaseInference() {
        try {
            llmInference?.close()
        } catch (e: Exception) {
            Log.w(TAG, "releaseInference failed: ${e.javaClass.simpleName}")
        } finally {
            llmInference = null
            cachedPath = null
            cachedMaxTokens = 256
        }
    }

    fun generateResponse(modelPath: String, prompt: String, maxTokens: Int, result: MethodChannel.Result) {
        val replied = AtomicBoolean(false)
        fun replySuccess(value: String?) {
            if (replied.compareAndSet(false, true)) mainHandler.post { result.success(value) }
        }
        fun replyError(code: String, message: String) {
            if (replied.compareAndSet(false, true)) mainHandler.post { result.error(code, message, null) }
        }

        if (closed.get()) {
            replyError("LLM_CLOSED", "Local LLM runtime is closed")
            return
        }
        if (prompt.isBlank() || prompt.length > MAX_PROMPT_CHARS) {
            replyError("LLM_INVALID_PROMPT", "Prompt is empty or exceeds size limit")
            return
        }
        try {
            executor.execute {
                if (closed.get()) {
                    replyError("LLM_CLOSED", "Local LLM runtime is closed")
                    return@execute
                }
                val modelFile = resolveValidatedModel(modelPath)
                if (modelFile == null) {
                    replyError("LLM_INVALID_MODEL", "Model file is unavailable or invalid")
                    return@execute
                }
                try {
                    val inference = ensureInference(modelFile.path, maxTokens)
                    val output = inference.generateResponse(prompt)
                    replySuccess(output)
                } catch (e: Exception) {
                    Log.w(TAG, "generateResponse failed: ${e.javaClass.simpleName}")
                    replyError("LLM_ERROR", "Local LLM inference failed (${e.javaClass.simpleName})")
                }
            }
        } catch (_: RejectedExecutionException) {
            replyError("LLM_CLOSED", "Local LLM runtime is closed")
        }
    }

    fun streamResponse(modelPath: String, prompt: String, maxTokens: Int, sink: EventChannel.EventSink?) {
        if (sink == null) return
        cancelStream()
        val session = StreamSession(sink)
        activeSession.set(session)

        fun emitError(code: String, message: String) {
            if (!session.active.compareAndSet(true, false)) return
            if (!session.terminated.compareAndSet(false, true)) return
            mainHandler.post { session.sink.error(code, message, null) }
        }
        fun postDoneIfOpen() {
            mainHandler.post {
                if (session.active.compareAndSet(true, false) && session.terminated.compareAndSet(false, true)) {
                    session.sink.endOfStream()
                }
            }
        }

        if (closed.get()) {
            emitError("LLM_CLOSED", "Local LLM runtime is closed")
            return
        }
        if (prompt.isBlank() || prompt.length > MAX_PROMPT_CHARS) {
            emitError("LLM_INVALID_PROMPT", "Prompt is empty or exceeds size limit")
            return
        }
        try {
            executor.execute {
                if (!session.active.get() || closed.get()) return@execute
                val modelFile = resolveValidatedModel(modelPath)
                if (modelFile == null) {
                    emitError("LLM_INVALID_MODEL", "Model file is unavailable or invalid")
                    return@execute
                }
                try {
                    val inference = ensureInference(modelFile.path, maxTokens)
                    val future = inference.generateResponseAsync(prompt) { partial, done ->
                        if (!session.active.get()) return@generateResponseAsync
                        mainHandler.post {
                            if (!session.active.get()) return@post
                            if (partial.isNotEmpty()) session.sink.success(partial)
                            if (done && session.active.compareAndSet(true, false) && session.terminated.compareAndSet(false, true)) {
                                session.sink.endOfStream()
                            }
                        }
                    }
                    session.future = future
                    if (!session.active.get()) {
                        future.cancel(true)
                        return@execute
                    }
                    future.get(STREAM_TIMEOUT_SECONDS, TimeUnit.SECONDS)
                    if (session.active.get()) postDoneIfOpen()
                } catch (_: CancellationException) {
                    // Stream was canceled by caller or lifecycle teardown.
                } catch (_: TimeoutException) {
                    session.future?.cancel(true)
                    releaseInference()
                    emitError("LLM_TIMEOUT", "Local LLM inference timed out")
                } catch (e: Exception) {
                    Log.w(TAG, "streamResponse failed: ${e.javaClass.simpleName}")
                    emitError("LLM_STREAM_ERROR", "Local LLM inference failed (${e.javaClass.simpleName})")
                } finally {
                    session.future = null
                    activeSession.compareAndSet(session, null)
                }
            }
        } catch (_: RejectedExecutionException) {
            emitError("LLM_CLOSED", "Local LLM runtime is closed")
        }
    }

    fun cancelStream() {
        val session = activeSession.getAndSet(null) ?: return
        session.active.set(false)
        session.terminated.set(true)
        session.future?.cancel(true)
        session.future = null
    }

    fun close() {
        if (!closed.compareAndSet(false, true)) return
        cancelStream()
        try {
            executor.execute { releaseInference() }
        } catch (_: RejectedExecutionException) {
            // Executor already terminated.
        }
        executor.shutdown()
    }
}
