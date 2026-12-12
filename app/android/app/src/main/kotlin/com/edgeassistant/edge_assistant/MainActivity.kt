package com.edgeassistant.edge_assistant

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var deviceStateBridge: DeviceStateBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        deviceStateBridge?.dispose()
        deviceStateBridge = DeviceStateBridge(
            applicationContext = applicationContext,
            messenger = flutterEngine.dartExecutor.binaryMessenger,
        )
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        deviceStateBridge?.dispose()
        deviceStateBridge = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
