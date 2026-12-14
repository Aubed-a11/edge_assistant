package com.edgeassistant.edge_assistant

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var deviceStateBridge: DeviceStateBridge? = null
    private var visionImageBridge: VisionImageBridge? = null
    private var phoneActionBridge: PhoneActionBridge? = null
    private var speechRecognizerBridge: AndroidSpeechRecognizerBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        deviceStateBridge?.dispose()
        deviceStateBridge = DeviceStateBridge(
            applicationContext = applicationContext,
            messenger = messenger,
        )

        visionImageBridge?.dispose()
        visionImageBridge = VisionImageBridge(
            activity = this,
            messenger = messenger,
        )

        phoneActionBridge?.dispose()
        phoneActionBridge = PhoneActionBridge(
            activity = this,
            messenger = messenger,
        )

        speechRecognizerBridge?.dispose()
        speechRecognizerBridge = AndroidSpeechRecognizerBridge(
            activity = this,
            messenger = messenger,
        )
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (visionImageBridge?.handleActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (speechRecognizerBridge?.handlePermissionResult(requestCode, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        deviceStateBridge?.dispose()
        deviceStateBridge = null
        visionImageBridge?.dispose()
        visionImageBridge = null
        phoneActionBridge?.dispose()
        phoneActionBridge = null
        speechRecognizerBridge?.dispose()
        speechRecognizerBridge = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
