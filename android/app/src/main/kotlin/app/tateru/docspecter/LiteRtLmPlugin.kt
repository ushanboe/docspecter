package app.tateru.docspecter

import android.content.Context
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.*

import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.SamplerConfig
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Message
import com.google.ai.edge.litertlm.MessageCallback

class LiteRtLmPlugin private constructor(
    private val context: Context,
    private val messenger: BinaryMessenger
) : MethodChannel.MethodCallHandler {

    companion object {
        private const val TAG = "LiteRtLm"
        private const val METHOD_CHANNEL = "specter/gemma"
        private const val EVENT_CHANNEL = "specter/gemma/stream"

        fun register(messenger: BinaryMessenger, context: Context) {
            val plugin = LiteRtLmPlugin(context, messenger)
            MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler(plugin)
            EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(plugin.StreamHandler())
        }
    }

    private var engine: Engine? = null
    private var conversation: Conversation? = null
    private val scope = CoroutineScope(Dispatchers.Default + SupervisorJob())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "initialize" -> {
                val modelPath = call.argument<String>("modelPath")
                if (modelPath.isNullOrEmpty()) {
                    result.error("BAD_ARGS", "initialize requires 'modelPath'", null)
                    return
                }
                val backendStr = call.argument<String>("backend") ?: "gpu"

                scope.launch {
                    try {
                        try { conversation?.close() } catch (_: Exception) {}
                        conversation = null
                        try { engine?.close() } catch (_: Exception) {}
                        engine = null

                        val useGpu = backendStr != "cpu"
                        var initSuccess = false

                        if (useGpu) {
                            try {
                                Log.d(TAG, "Attempting GPU init for: $modelPath")
                                val eng = Engine(EngineConfig(
                                    modelPath = modelPath,
                                    backend = Backend.GPU(),
                                    visionBackend = Backend.GPU(),
                                    audioBackend = Backend.CPU(),
                                    cacheDir = context.cacheDir.path,
                                ))
                                eng.initialize()
                                engine = eng
                                initSuccess = true
                                Log.d(TAG, "GPU init succeeded")
                            } catch (gpuErr: Exception) {
                                Log.w(TAG, "GPU init failed, falling back to CPU: ${gpuErr.message}")
                                try { engine?.close() } catch (_: Exception) {}
                                engine = null
                            }
                        }

                        if (!initSuccess) {
                            Log.d(TAG, "Attempting CPU init for: $modelPath")
                            val eng = Engine(EngineConfig(
                                modelPath = modelPath,
                                backend = Backend.CPU(),
                                visionBackend = Backend.CPU(),
                                audioBackend = Backend.CPU(),
                                cacheDir = context.cacheDir.path,
                            ))
                            eng.initialize()
                            engine = eng
                            Log.d(TAG, "CPU init succeeded")
                        }

                        withContext(Dispatchers.Main) {
                            result.success(true)
                        }
                    } catch (e: Exception) {
                        Log.e(TAG, "Engine init failed completely: ${e.message}", e)
                        withContext(Dispatchers.Main) {
                            result.error("INIT_FAILED", "Engine init failed: ${e.message}", e.stackTraceToString())
                        }
                    }
                }
            }
            "cancel" -> {
                try { conversation?.cancelProcess() } catch (_: Exception) {}
                result.success(true)
            }
            "dispose" -> {
                try { conversation?.cancelProcess() } catch (_: Exception) {}
                try { conversation?.close() } catch (_: Exception) {}
                conversation = null
                try { engine?.close() } catch (_: Exception) {}
                engine = null
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    inner class StreamHandler : EventChannel.StreamHandler {
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
            if (events == null) return
            if (engine == null) {
                events.error("NO_ENGINE", "Engine not initialized. Call initialize() first.", null)
                return
            }

            val args = arguments as? Map<*, *> ?: run {
                events.error("BAD_ARGS", "Missing arguments", null)
                return
            }

            @Suppress("UNCHECKED_CAST")
            val messages = args["messages"] as? List<Map<String, String>> ?: emptyList()
            val temperature = (args["temperature"] as? Double) ?: 0.85
            val topK = (args["topK"] as? Int) ?: 40
            val topP = (args["topP"] as? Double) ?: 0.95

            try {
                try { conversation?.close() } catch (_: Exception) {}

                // MISTAKES.md #89: system prompt MUST be inside messages[] with role=system.
                val systemMsg = messages.firstOrNull { it["role"] == "system" }?.get("content")

                val conv = engine!!.createConversation(ConversationConfig(
                    systemInstruction = if (systemMsg != null) Contents.of(systemMsg) else null,
                    samplerConfig = SamplerConfig(
                        topK = topK,
                        topP = topP,
                        temperature = temperature
                    ),
                ))
                conversation = conv

                val lastUserMsg = messages.lastOrNull { it["role"] == "user" }?.get("content") ?: ""
                val contents = Contents.of(listOf(Content.Text(lastUserMsg)))

                Log.d(TAG, "SPECTER_KOTLIN msgCount=${messages.size} systemLen=${systemMsg?.length ?: 0} userLen=${lastUserMsg.length}")
                Log.d(TAG, "SPECTER_KOTLIN systemPromptStart=${systemMsg?.take(200) ?: "NULL"}")
                Log.d(TAG, "SPECTER_KOTLIN userMsgStart=${lastUserMsg.take(300)}")
                Log.d(TAG, "Starting inference: temp=$temperature, topK=$topK")

                conv.sendMessageAsync(
                    contents,
                    object : MessageCallback {
                        override fun onMessage(message: Message) {
                            val text = message.toString()
                            Log.v(TAG, "Token: \"${text.take(20)}\"")
                            android.os.Handler(android.os.Looper.getMainLooper()).post {
                                if (text.isNotEmpty()) {
                                    events.success(text)
                                }
                            }
                        }

                        override fun onDone() {
                            Log.d(TAG, "Generation complete")
                            android.os.Handler(android.os.Looper.getMainLooper()).post {
                                events.success("__DONE__")
                                events.endOfStream()
                            }
                        }

                        override fun onError(throwable: Throwable) {
                            Log.e(TAG, "Inference error: ${throwable.message}", throwable)
                            android.os.Handler(android.os.Looper.getMainLooper()).post {
                                if (throwable is CancellationException) {
                                    events.success("__DONE__")
                                    events.endOfStream()
                                } else {
                                    events.error("INFERENCE_ERROR", "Inference failed: ${throwable.message}", throwable.stackTraceToString())
                                }
                            }
                        }
                    },
                )
            } catch (e: Exception) {
                Log.e(TAG, "Failed to start inference: ${e.message}", e)
                events.error("INFERENCE_ERROR", "Failed to start: ${e.message}", e.stackTraceToString())
            }
        }

        override fun onCancel(arguments: Any?) {
            try { conversation?.cancelProcess() } catch (_: Exception) {}
        }
    }
}
