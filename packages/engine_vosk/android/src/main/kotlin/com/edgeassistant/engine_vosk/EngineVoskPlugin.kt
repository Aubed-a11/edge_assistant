package com.edgeassistant.engine_vosk

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry
import org.vosk.Model
import org.vosk.Recognizer
import org.vosk.android.RecognitionListener
import org.vosk.android.SpeechService
import java.io.File
import java.util.concurrent.Executors

/**
 * Custom Flutter Android plugin wrapping `com.alphacephei:vosk-android:0.3.75`
 * without blocking the main UI thread.
 */
class EngineVoskPlugin :
    FlutterPlugin,
    MethodCallHandler,
    EventChannel.StreamHandler,
    ActivityAware,
    PluginRegistry.RequestPermissionsResultListener {

    companion object {
        const val METHOD_CHANNEL = "com.edgeassistant.engine_vosk/methods"
        const val EVENT_CHANNEL = "com.edgeassistant.engine_vosk/transcripts"
        private const val REQUEST_RECORD_AUDIO = 41023
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val workerExecutor = Executors.newSingleThreadExecutor()

    private lateinit var applicationContext: Context
    private var methodChannel: MethodChannel? = null
    private var eventChannel: EventChannel? = null
    private var eventSink: EventChannel.EventSink? = null

    private var activity: Activity? = null
    private var activityBinding: ActivityPluginBinding? = null

    private var voskModel: Model? = null
    private var loadedModelPath: String? = null
    private var recognizer: Recognizer? = null
    private var speechService: SpeechService? = null

    private var pendingPermissionResult: Result? = null
    private var pendingSampleRate: Float = 16000.0f

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        methodChannel = MethodChannel(binding.binaryMessenger, METHOD_CHANNEL).apply {
            setMethodCallHandler(this@EngineVoskPlugin)
        }
        eventChannel = EventChannel(binding.binaryMessenger, EVENT_CHANNEL).apply {
            setStreamHandler(this@EngineVoskPlugin)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel?.setMethodCallHandler(null)
        methodChannel = null
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        workerExecutor.execute {
            releaseResourcesInternal()
        }
        workerExecutor.shutdown()
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        attachActivity(binding)
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        attachActivity(binding)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        detachActivity()
    }

    override fun onDetachedFromActivity() {
        detachActivity()
    }

    private fun attachActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    private fun detachActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding = null
        activity = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "initModel" -> {
                val modelPath = call.argument<String>("modelPath")
                if (modelPath.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "modelPath is required.", null)
                    return
                }
                initModel(modelPath, result)
            }
            "startListening" -> {
                val rate = (call.argument<Number>("sampleRate")?.toFloat()) ?: 16000.0f
                startListeningWithPermissionCheck(rate, result)
            }
            "stopListening" -> {
                stopListening(result)
            }
            "dispose" -> {
                disposeNative(result)
            }
            else -> result.notImplemented()
        }
    }

    private fun initModel(modelPath: String, result: Result) {
        workerExecutor.execute {
            try {
                if (voskModel != null && loadedModelPath == modelPath) {
                    mainHandler.post { result.success(null) }
                    return@execute
                }
                val dir = File(modelPath)
                if (!dir.exists() || !dir.isDirectory || dir.list()?.isEmpty() != false) {
                    mainHandler.post {
                        result.error(
                            "MODEL_NOT_FOUND",
                            "Modèle Vosk introuvable : $modelPath",
                            null,
                        )
                    }
                    return@execute
                }

                stopListeningInternal()
                voskModel?.close()
                voskModel = Model(modelPath)
                loadedModelPath = modelPath
                mainHandler.post { result.success(null) }
            } catch (e: Exception) {
                mainHandler.post {
                    result.error(
                        "MODEL_LOAD_FAILED",
                        "Échec de chargement du modèle Vosk : ${e.message}",
                        null,
                    )
                }
            }
        }
    }

    private fun startListeningWithPermissionCheck(sampleRate: Float, result: Result) {
        val granted = ContextCompat.checkSelfPermission(
            applicationContext,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED

        if (granted) {
            startListeningInternal(sampleRate, result)
            return
        }

        val currentActivity = activity
        if (currentActivity == null) {
            result.error(
                "PERMISSION_DENIED",
                "Permission microphone requise mais aucune activité active.",
                null,
            )
            return
        }

        pendingPermissionResult = result
        pendingSampleRate = sampleRate
        ActivityCompat.requestPermissions(
            currentActivity,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            REQUEST_RECORD_AUDIO,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_RECORD_AUDIO) return false
        val callback = pendingPermissionResult
        pendingPermissionResult = null
        if (callback == null) return true

        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (!granted) {
            callback.error(
                "PERMISSION_DENIED",
                "Permission microphone refusée par l'utilisateur.",
                null,
            )
            return true
        }
        startListeningInternal(pendingSampleRate, callback)
        return true
    }

    private fun startListeningInternal(sampleRate: Float, result: Result) {
        workerExecutor.execute {
            try {
                val activeModel = voskModel
                if (activeModel == null) {
                    mainHandler.post {
                        result.error(
                            "MODEL_NOT_FOUND",
                            "Modèle Vosk non initialisé avant écoute.",
                            null,
                        )
                    }
                    return@execute
                }

                stopListeningInternal()
                val rec = Recognizer(activeModel, sampleRate)
                val service = SpeechService(rec, sampleRate)
                recognizer = rec
                speechService = service
                service.startListening(recognitionListener)
                mainHandler.post { result.success(null) }
            } catch (e: Exception) {
                stopListeningInternal()
                mainHandler.post {
                    result.error(
                        "STT_START_FAILED",
                        "Impossible de démarrer l'écoute Vosk : ${e.message}",
                        null,
                    )
                }
            }
        }
    }

    private fun stopListening(result: Result) {
        workerExecutor.execute {
            stopListeningInternal()
            mainHandler.post { result.success(null) }
        }
    }

    private fun disposeNative(result: Result) {
        workerExecutor.execute {
            releaseResourcesInternal()
            mainHandler.post { result.success(null) }
        }
    }

    private fun stopListeningInternal() {
        speechService?.runCatching {
            stop()
            shutdown()
        }
        speechService = null
        recognizer?.runCatching { close() }
        recognizer = null
    }

    private fun releaseResourcesInternal() {
        stopListeningInternal()
        voskModel?.runCatching { close() }
        voskModel = null
        loadedModelPath = null
    }

    private val recognitionListener = object : RecognitionListener {
        override fun onPartialResult(hypothesis: String?) {
            emitTranscriptEvent(type = "partial", rawJson = hypothesis ?: "", isFinal = false)
        }

        override fun onResult(hypothesis: String?) {
            emitTranscriptEvent(type = "result", rawJson = hypothesis ?: "", isFinal = true)
        }

        override fun onFinalResult(hypothesis: String?) {
            emitTranscriptEvent(type = "final", rawJson = hypothesis ?: "", isFinal = true)
        }

        override fun onError(exception: Exception?) {
            mainHandler.post {
                eventSink?.error(
                    "VOSK_ERROR",
                    exception?.message ?: "Erreur pendant la reconnaissance vocale.",
                    null,
                )
            }
        }

        override fun onTimeout() {
            emitTranscriptEvent(
                type = "timeout",
                rawJson = "{\"text\":\"\"}",
                isFinal = true,
            )
        }
    }

    private fun emitTranscriptEvent(type: String, rawJson: String, isFinal: Boolean) {
        val payload = hashMapOf<String, Any>(
            "type" to type,
            "rawJson" to rawJson,
            "isFinal" to isFinal,
        )
        mainHandler.post {
            eventSink?.success(payload)
        }
    }
}
