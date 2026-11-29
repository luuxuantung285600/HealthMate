package com.example.healthmate

import android.content.Intent
import androidx.activity.result.ActivityResultLauncher
import androidx.health.connect.client.PermissionController
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private lateinit var privateData: PrivateLocalData
    private lateinit var wellness: WellnessBridge
    private val healthConnectLauncher: ActivityResultLauncher<Set<String>> =
        registerForActivityResult(
            PermissionController.createRequestPermissionResultContract(),
        ) { granted ->
            if (::wellness.isInitialized) {
                wellness.onHealthConnectPermissionsResult(granted)
            }
        }

    fun launchHealthConnectPermissions(permissions: Set<String>) {
        healthConnectLauncher.launch(permissions)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        privateData = PrivateLocalData(this)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "healthmate/private_local_data",
        ).setMethodCallHandler(privateData)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "healthmate/wellness",
        )
        wellness = WellnessBridge(this, channel)
        channel.setMethodCallHandler(wellness)
        wellness.receiveIntent(intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (::privateData.isInitialized && privateData.onActivityResult(requestCode, resultCode, data)) return
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (::wellness.isInitialized) wellness.receiveIntent(intent)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (::wellness.isInitialized && wellness.onPermissionResult(requestCode, grantResults)) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
