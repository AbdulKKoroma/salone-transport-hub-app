package com.example.salone_transport_hub

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val exportRequest = 7820
    private var exportResult: MethodChannel.Result? = null
    private var exportData: String? = null

    private var permissionResult: MethodChannel.Result? = null
    private fun fetchToken(result: MethodChannel.Result) {
        try {
            com.google.firebase.messaging.FirebaseMessaging.getInstance().token.addOnCompleteListener {
                if (it.isSuccessful) result.success(it.result)
                else result.error("firebase", "Device messaging is unavailable.", null)
            }
        } catch (e: Exception) { result.error("firebase", "Configure Firebase for this Android build.", null) }
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<String>, grants: IntArray) {
        super.onRequestPermissionsResult(code, names, grants)
        if (code == 7821) {
            val result = permissionResult ?: return
            permissionResult = null
            if (grants.firstOrNull() == android.content.pm.PackageManager.PERMISSION_GRANTED) fetchToken(result)
            else result.error("permission", "Allow notifications in Android settings.", null)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences("rideAlerts", MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,"salone/device_alerts").setMethodCallHandler { call, result ->
            when (call.method) {
                "owner" -> result.success(prefs.getString("owner",null))
                "consume" -> {
                    val event = intent?.getLongExtra("event",0L) ?: 0L
                    val owner = intent?.getStringExtra("owner")
                    intent?.removeExtra("event")
                    result.success(if(event>0) mapOf("event" to event,"owner" to owner) else null)
                }
                "enabled" -> {prefs.edit().putString("owner",call.arguments as String).apply();result.success(null)}
                "disable" -> {
                    prefs.edit().remove("owner").apply()
                    (getSystemService(NOTIFICATION_SERVICE) as android.app.NotificationManager).cancelAll()
                    result.success(null)
                }
                "refreshToken" -> fetchToken(result)
                "enable" -> {
                    if(android.os.Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) {
                        if(permissionResult!=null) result.error("busy","Permission request pending.",null)
                        else {permissionResult=result;requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),7821)}
                    } else fetchToken(result)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "salone/account_export")
            .setMethodCallHandler { call, result ->
                if (call.method != "saveJson") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val data = call.arguments as? String
                if (data == null || exportResult != null) {
                    result.error("unavailable", "Finish the current export first.", null)
                    return@setMethodCallHandler
                }
                exportData = data
                exportResult = result
                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/json"
                    putExtra(Intent.EXTRA_TITLE, "salone-account.json")
                }
                try {
                    startActivityForResult(intent, exportRequest)
                } catch (e: Exception) {
                    exportResult = null
                    exportData = null
                    result.error("picker", "The document picker is unavailable.", null)
                }
            }
    }

    @Deprecated("Flutter activity result compatibility")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != exportRequest) return
        val result = exportResult ?: return
        val payload = exportData
        val uri = data?.data
        exportResult = null
        exportData = null
        if (resultCode != Activity.RESULT_OK || uri == null || payload == null) {
            result.success(false)
            return
        }
        Thread {
            try {
                val output = contentResolver.openOutputStream(uri, "wt")
                    ?: throw IllegalStateException("No output stream")
                output.bufferedWriter(Charsets.UTF_8).use { it.write(payload) }
                runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                runOnUiThread { result.error("write", "Could not save the selected document.", null) }
            }
        }.start()
    }
}
