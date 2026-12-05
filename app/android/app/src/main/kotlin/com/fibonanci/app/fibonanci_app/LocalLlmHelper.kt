package com.fibonanci.app.fibonanci_app

import android.content.Context
import com.google.mediapipe.tasks.genai.llminference.LlmInference
import io.flutter.plugin.common.MethodChannel
import java.io.File

class LocalLlmHelper(private val context: Context) {
    private var cachedPath: String? = null
    private var llmInference: LlmInference? = null

    fun generateResponse(modelPath: String, prompt: String, result: MethodChannel.Result) {
        Thread {
            try {
                val file = File(modelPath)
                if (!file.exists()) {
                    result.success(null)
                    return@Thread
                }
                if (llmInference == null || cachedPath != modelPath) {
                    llmInference?.close()
                    val options = LlmInference.LlmInferenceOptions.builder()
                        .setModelPath(modelPath)
                        .setMaxTokens(256)
                        .build()
                    llmInference = LlmInference.createFromOptions(context, options)
                    cachedPath = modelPath
                }
                val output = llmInference?.generateResponse(prompt)
                result.success(output)
            } catch (_: Throwable) {
                result.success(null)
            }
        }.start()
    }

    fun close() {
        try {
            llmInference?.close()
            llmInference = null
            cachedPath = null
        } catch (_: Throwable) {}
    }
}
