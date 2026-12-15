package com.edgeassistant.edge_assistant

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Build
import android.provider.AlarmClock
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * Native Android Intent dispatcher for allowlisted phone commands (`US-A2`).
 *
 * Resolves real launcher activities via `PackageManager.getLaunchIntentForPackage`
 * across stock and Tecno HiOS package names, eliminating `ActivityNotFoundException`
 * caused by guessing component names with bare `ACTION_MAIN` intents.
 */
class PhoneActionBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.edgeassistant.edge_assistant/phone_action"

        private val OEM_PACKAGE_FALLBACKS: Map<String, List<String>> = mapOf(
            "com.whatsapp" to listOf("com.whatsapp", "com.whatsapp.w4b"),
            "com.google.android.deskclock" to listOf(
                "com.google.android.deskclock",
                "com.transsion.deskclock",
                "com.android.deskclock",
            ),
            "com.google.android.calculator" to listOf(
                "com.google.android.calculator",
                "com.transsion.calculator",
                "com.android.calculator2",
            ),
            "com.google.android.apps.messaging" to listOf(
                "com.google.android.apps.messaging",
                "com.android.mms",
                "com.transsion.mms",
            ),
            "com.google.android.dialer" to listOf(
                "com.google.android.dialer",
                "com.sh.smart.caller",
                "com.android.dialer",
            ),
            "com.google.android.contacts" to listOf(
                "com.google.android.contacts",
                "com.sh.smart.contacts",
                "com.android.contacts",
            ),
            "com.android.chrome" to listOf(
                "com.android.chrome",
                "com.transsion.phoenix",
            ),
            "com.spotify.music" to listOf(
                "com.spotify.music",
                "com.google.android.apps.youtube.music",
                "com.transsion.music",
                "com.android.music",
            ),
            "com.google.android.apps.youtube.music" to listOf(
                "com.google.android.apps.youtube.music",
                "com.spotify.music",
                "com.transsion.music",
            ),
            "com.google.android.apps.photos" to listOf(
                "com.google.android.apps.photos",
                "com.gallery20",
                "com.transsion.gallery",
                "com.android.gallery3d",
            ),
            "com.google.android.documentsui" to listOf(
                "com.google.android.apps.nbu.files",
                "com.transsion.filemanagerx",
                "com.google.android.documentsui",
                "com.android.documentsui",
            ),
            "com.google.android.calendar" to listOf(
                "com.google.android.calendar",
                "com.transsion.calendar",
                "com.android.calendar",
            ),
            "com.google.android.keep" to listOf(
                "com.google.android.keep",
                "com.transsion.notepad",
                "com.transsion.notes",
            ),
        )
    }

    private val channel = MethodChannel(messenger, CHANNEL_NAME).apply {
        setMethodCallHandler(this@PhoneActionBridge)
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        if (call.method != "launch") {
            result.notImplemented()
            return
        }

        val action = call.argument<String>("action")
        if (action.isNullOrBlank()) {
            result.error("INVALID_ARGS", "action is required.", null)
            return
        }
        val pkg = call.argument<String>("package")
        val category = call.argument<String>("category")
        val arguments = call.argument<Map<String, Any?>>("arguments")
        val flags = call.argument<List<Int>>("flags")

        when {
            action == Intent.ACTION_MAIN && !pkg.isNullOrBlank() ->
                launchAppPackage(pkg, result)
            action == AlarmClock.ACTION_SET_ALARM ->
                launchAlarmIntent(arguments, result)
            action == "android.settings.panel.action.WIFI" ->
                launchWifiSettings(result)
            else ->
                launchGenericIntent(action, pkg, category, arguments, flags, result)
        }
    }

    private fun launchAppPackage(pkg: String, result: Result) {
        val pm = activity.packageManager
        val candidates = OEM_PACKAGE_FALLBACKS[pkg] ?: listOf(pkg)
        var launchIntent: Intent? = null
        for (candidate in candidates) {
            launchIntent = pm.getLaunchIntentForPackage(candidate)
            if (launchIntent != null) break
        }

        if (launchIntent == null && pkg == "com.android.settings") {
            launchIntent = Intent(Settings.ACTION_SETTINGS)
        }

        if (launchIntent == null) {
            result.error(
                "NOT_FOUND",
                "Application non installée sur ce téléphone ($pkg).",
                null,
            )
            return
        }

        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startSafely(
            intent = launchIntent,
            notFoundMessage = "Impossible d'ouvrir l'application ($pkg).",
            result = result,
        )
    }

    private fun launchAlarmIntent(arguments: Map<String, Any?>?, result: Result) {
        val intent = Intent(AlarmClock.ACTION_SET_ALARM).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            applyExtras(this, arguments)
        }
        startSafely(
            intent = intent,
            notFoundMessage = "Aucune application Horloge compatible pour créer l'alarme.",
            result = result,
        )
    }

    private fun launchWifiSettings(result: Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val panelIntent = Intent(Settings.Panel.ACTION_WIFI).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            try {
                activity.startActivity(panelIntent)
                result.success(null)
                return
            } catch (_: ActivityNotFoundException) {
                // Fall back to full Wi-Fi settings activity below.
            } catch (_: SecurityException) {
                // Fall back to full Wi-Fi settings activity below.
            }
        }

        val fallback = Intent(Settings.ACTION_WIFI_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startSafely(
            intent = fallback,
            notFoundMessage = "Paramètres Wi-Fi indisponibles sur cet appareil.",
            result = result,
        )
    }

    private fun launchGenericIntent(
        action: String,
        pkg: String?,
        category: String?,
        arguments: Map<String, Any?>?,
        flags: List<Int>?,
        result: Result,
    ) {
        val intent = Intent(action).apply {
            if (!pkg.isNullOrBlank()) {
                setPackage(pkg)
            }
            if (!category.isNullOrBlank()) {
                addCategory(category)
            }
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            flags?.forEach { addFlags(it) }
            applyExtras(this, arguments)
        }
        startSafely(
            intent = intent,
            notFoundMessage = "Action Android indisponible ($action).",
            result = result,
        )
    }

    private fun applyExtras(intent: Intent, arguments: Map<String, Any?>?) {
        if (arguments == null) return
        for ((key, value) in arguments) {
            when (value) {
                is Int -> intent.putExtra(key, value)
                is Number -> intent.putExtra(key, value.toInt())
                is Boolean -> intent.putExtra(key, value)
                is String -> intent.putExtra(key, value)
            }
        }
    }

    private fun startSafely(intent: Intent, notFoundMessage: String, result: Result) {
        try {
            activity.startActivity(intent)
            result.success(null)
        } catch (_: ActivityNotFoundException) {
            result.error("NOT_FOUND", notFoundMessage, null)
        } catch (e: SecurityException) {
            result.error(
                "PERMISSION_DENIED",
                e.message ?: "Permission refusée pour cette action.",
                null,
            )
        } catch (e: Exception) {
            result.error(
                "INTENT_FAILED",
                e.message ?: "Erreur lors du lancement de l'action.",
                null,
            )
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }
}
