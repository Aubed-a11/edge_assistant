package com.edgeassistant.edge_assistant

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * Native Android [SpeechRecognizer] bridge used as an automatic runtime
 * fallback when offline Vosk model files (`vosk-model-small-fr`) are not yet
 * deployed on the phone.
 */
class AndroidSpeechRecognizerBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "com.edgeassistant.edge_assistant/android_stt/methods"
        const val EVENT_CHANNEL = "com.edgeassistant.edge_assistant/android_stt/events"
        private const val REQUEST_RECORD_AUDIO = 42023
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL).apply {
        setMethodCallHandler(this@AndroidSpeechRecognizerBridge)
    }
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL).apply {
        setStreamHandler(this@AndroidSpeechRecognizerBridge)
    }

    private var eventSink: EventChannel.EventSink? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var pendingPermissionResult: Result? = null
    private var pendingLocale: String = "fr-FR"
    private var pendingPreferOffline: Boolean = true

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "startListening" -> {
                val locale = call.argument<String>("locale") ?: "fr-FR"
                val preferOffline = call.argument<Boolean>("preferOffline") ?: true
                startListeningWithPermission(locale, preferOffline, result)
            }
            "stopListening" -> stopListening(result)
            "dispose" -> disposeNative(result)
            else -> result.notImplemented()
        }
    }

    private fun startListeningWithPermission(
        locale: String,
        preferOffline: Boolean,
        result: Result,
    ) {
        val granted = ContextCompat.checkSelfPermission(
            activity.applicationContext,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED

        if (granted) {
            startListeningOnMain(locale, preferOffline, result)
            return
        }

        pendingPermissionResult = result
        pendingLocale = locale
        pendingPreferOffline = preferOffline
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            REQUEST_RECORD_AUDIO,
        )
    }

    fun handlePermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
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
        startListeningOnMain(pendingLocale, pendingPreferOffline, callback)
        return true
    }

    private fun startListeningOnMain(
        locale: String,
        preferOffline: Boolean,
        result: Result,
    ) {
        mainHandler.post {
            if (!SpeechRecognizer.isRecognitionAvailable(activity.applicationContext)) {
                result.error(
                    "STT_UNAVAILABLE",
                    "Aucun service vocal Android disponible et modèle Vosk absent.",
                    null,
                )
                return@post
            }

            try {
                destroyRecognizerInternal()
                val rec = SpeechRecognizer.createSpeechRecognizer(activity)
                rec.setRecognitionListener(recognitionListener)
                speechRecognizer = rec

                val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                    )
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_PREFERENCE, locale)
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, preferOffline)
                    putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
                }
                rec.startListening(intent)
                result.success(null)
            } catch (e: Exception) {
                destroyRecognizerInternal()
                result.error(
                    "STT_ERROR",
                    "Impossible de démarrer la reconnaissance vocale Android : ${e.message}",
                    null,
                )
            }
        }
    }

    private fun stopListening(result: Result) {
        mainHandler.post {
            runCatching { speechRecognizer?.stopListening() }
            destroyRecognizerInternal()
            result.success(null)
        }
    }

    private fun disposeNative(result: Result) {
        mainHandler.post {
            destroyRecognizerInternal()
            result.success(null)
        }
    }

    private fun destroyRecognizerInternal() {
        speechRecognizer?.runCatching {
            cancel()
            destroy()
        }
        speechRecognizer = null
    }

    private val recognitionListener = object : RecognitionListener {
        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onRmsChanged(rmsdB: Float) {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onEvent(eventType: Int, params: Bundle?) {}

        override fun onPartialResults(partialResults: Bundle?) {
            val matches = partialResults
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
            val text = matches?.firstOrNull()?.trim().orEmpty()
            if (text.isEmpty()) return
            emitTranscript(text = text, isFinal = false, confidence = 0.8)
        }

        override fun onResults(results: Bundle?) {
            val matches = results
                ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
            val text = matches?.firstOrNull()?.trim().orEmpty()
            val scores = results?.getFloatArray(SpeechRecognizer.CONFIDENCE_SCORES)
            val conf = if (scores != null && scores.isNotEmpty() && scores[0] >= 0f) {
                scores[0].toDouble().coerceIn(0.0, 1.0)
            } else {
                0.9
            }
            destroyRecognizerInternal()
            emitTranscript(text = text, isFinal = true, confidence = conf)
        }

        override fun onError(error: Int) {
            destroyRecognizerInternal()
            when (error) {
                SpeechRecognizer.ERROR_NO_MATCH,
                SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> {
                    emitTranscript(text = "", isFinal = true, confidence = 0.0)
                }
                SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> {
                    emitError(
                        code = "PERMISSION_DENIED",
                        message = "Permission microphone requise pour la reconnaissance vocale.",
                    )
                }
                SpeechRecognizer.ERROR_NETWORK,
                SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> {
                    emitError(
                        code = "STT_NETWORK",
                        message = "Reconnaissance vocale hors ligne indisponible : activez le réseau ou copiez vosk-model-small-fr.",
                    )
                }
                SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> {
                    emitError(
                        code = "STT_BUSY",
                        message = "Service de reconnaissance vocale occupé, réessayez.",
                    )
                }
                else -> {
                    emitError(
                        code = "STT_ERROR",
                        message = "Erreur reconnaissance vocale Android (code $error).",
                    )
                }
            }
        }
    }

    private fun emitTranscript(text: String, isFinal: Boolean, confidence: Double) {
        val payload = hashMapOf<String, Any>(
            "text" to text,
            "isFinal" to isFinal,
            "confidence" to confidence,
        )
        mainHandler.post {
            eventSink?.success(payload)
        }
    }

    private fun emitError(code: String, message: String) {
        mainHandler.post {
            eventSink?.error(code, message, null)
        }
    }

    fun dispose() {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
        pendingPermissionResult = null
        mainHandler.post { destroyRecognizerInternal() }
    }
}
