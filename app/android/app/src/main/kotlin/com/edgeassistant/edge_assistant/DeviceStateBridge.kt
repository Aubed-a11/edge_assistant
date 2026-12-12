package com.edgeassistant.edge_assistant

import android.app.ActivityManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Exposes live Android connectivity, thermal state, and free RAM over Flutter
 * platform channels (`com.edgeassistant.device_state/{methods,events}`).
 */
class DeviceStateBridge(
    private val applicationContext: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "com.edgeassistant.device_state/methods"
        const val EVENT_CHANNEL = "com.edgeassistant.device_state/events"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL).apply {
        setMethodCallHandler(this@DeviceStateBridge)
    }
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL).apply {
        setStreamHandler(this@DeviceStateBridge)
    }

    private val connectivityManager =
        applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
    private val powerManager =
        applicationContext.getSystemService(Context.POWER_SERVICE) as PowerManager
    private val activityManager =
        applicationContext.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager

    private var eventSink: EventChannel.EventSink? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private var thermalListener: Any? = null
    private var batteryReceiver: BroadcastReceiver? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getDeviceState" -> result.success(readSnapshot())
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        registerWatchers()
        emitCurrentSnapshot()
    }

    override fun onCancel(arguments: Any?) {
        unregisterWatchers()
        eventSink = null
    }

    fun dispose() {
        unregisterWatchers()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        eventSink = null
    }

    private fun registerWatchers() {
        unregisterWatchers()

        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) = emitCurrentSnapshot()
            override fun onLost(network: Network) = emitCurrentSnapshot()
            override fun onCapabilitiesChanged(
                network: Network,
                networkCapabilities: NetworkCapabilities,
            ) = emitCurrentSnapshot()
        }
        runCatching {
            connectivityManager.registerDefaultNetworkCallback(callback)
            networkCallback = callback
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val listener = PowerManager.OnThermalStatusChangedListener {
                emitCurrentSnapshot()
            }
            runCatching {
                powerManager.addThermalStatusListener(listener)
                thermalListener = listener
            }
        } else {
            val receiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    emitCurrentSnapshot()
                }
            }
            runCatching {
                applicationContext.registerReceiver(
                    receiver,
                    IntentFilter(Intent.ACTION_BATTERY_CHANGED),
                )
                batteryReceiver = receiver
            }
        }
    }

    private fun unregisterWatchers() {
        networkCallback?.let { cb ->
            runCatching { connectivityManager.unregisterNetworkCallback(cb) }
        }
        networkCallback = null

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            (thermalListener as? PowerManager.OnThermalStatusChangedListener)?.let { listener ->
                runCatching { powerManager.removeThermalStatusListener(listener) }
            }
        }
        thermalListener = null

        batteryReceiver?.let { receiver ->
            runCatching { applicationContext.unregisterReceiver(receiver) }
        }
        batteryReceiver = null
    }

    private fun emitCurrentSnapshot() {
        val snapshot = readSnapshot()
        mainHandler.post {
            eventSink?.success(snapshot)
        }
    }

    private fun readSnapshot(): Map<String, Any> = hashMapOf(
        "network" to readNetworkType(),
        "thermal" to readThermalState(),
        "freeRamMb" to readFreeRamMb(),
    )

    private fun readNetworkType(): String {
        val caps = try {
            val active = connectivityManager.activeNetwork ?: return "offline"
            connectivityManager.getNetworkCapabilities(active) ?: return "offline"
        } catch (_: SecurityException) {
            return "offline"
        }
        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
            return "wifi"
        }
        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) {
            return "cellular"
        }
        return "offline"
    }

    private fun readThermalState(): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return when (powerManager.currentThermalStatus) {
                PowerManager.THERMAL_STATUS_MODERATE -> "warm"
                PowerManager.THERMAL_STATUS_SEVERE,
                PowerManager.THERMAL_STATUS_CRITICAL,
                PowerManager.THERMAL_STATUS_EMERGENCY,
                PowerManager.THERMAL_STATUS_SHUTDOWN,
                -> "hot"
                else -> "normal"
            }
        }
        val intent = runCatching {
            applicationContext.registerReceiver(
                null,
                IntentFilter(Intent.ACTION_BATTERY_CHANGED),
            )
        }.getOrNull()
        val tenthsC = intent?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 300) ?: 300
        return when {
            tenthsC >= 420 -> "hot"
            tenthsC >= 370 -> "warm"
            else -> "normal"
        }
    }

    private fun readFreeRamMb(): Int {
        val memInfo = ActivityManager.MemoryInfo()
        activityManager.getMemoryInfo(memInfo)
        return (memInfo.availMem / (1024L * 1024L)).toInt().coerceAtLeast(0)
    }
}
