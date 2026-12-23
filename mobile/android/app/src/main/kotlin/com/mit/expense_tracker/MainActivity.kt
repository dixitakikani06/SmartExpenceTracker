package com.mit.expense_tracker

import android.Manifest
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Exposes the SMS inbox to Dart over a method channel, and new bank SMS as a stream
 * (see [SmsEvents]). Reading happens on a background thread; results are posted back
 * on the main thread.
 */
class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.mit.expense_tracker/sms"
    private val io = Executors.newSingleThreadExecutor()
    private val smsPermissionRequest = 4711
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun onResume() {
        super.onResume()
        SmsEvents.screenVisible = true
    }

    override fun onPause() {
        SmsEvents.screenVisible = false
        super.onPause()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != smsPermissionRequest) return

        val result = pendingPermissionResult ?: return
        pendingPermissionResult = null
        val status = when {
            grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED } -> "granted"
            // No rationale after a denial means "Don't ask again" was chosen.
            !shouldShowRequestPermissionRationale(Manifest.permission.READ_SMS) -> "permanentlyDenied"
            else -> "denied"
        }
        result.success(status)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, SmsEvents.CHANNEL).setStreamHandler(SmsEvents)

        MethodChannel(messenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    if (SmsInbox.hasPermission(this)) {
                        result.success("granted")
                    } else if (pendingPermissionResult != null) {
                        result.error("BUSY", "A permission request is already open", null)
                    } else {
                        pendingPermissionResult = result
                        requestPermissions(SmsInbox.permissions, smsPermissionRequest)
                    }
                }
                "hasPermission" -> result.success(SmsInbox.hasPermission(this))
                "readInbox" -> {
                    if (checkSelfPermission(Manifest.permission.READ_SMS) != PackageManager.PERMISSION_GRANTED) {
                        result.error("PERMISSION_DENIED", "READ_SMS permission not granted", null)
                        return@setMethodCallHandler
                    }

                    val since = (call.argument<Number>("sinceMillis") ?: 0L).toLong()
                    val limit = (call.argument<Number>("limit") ?: 5000).toInt()

                    io.execute {
                        try {
                            val messages = SmsInbox.read(this, since, limit)
                            runOnUiThread { result.success(messages) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("READ_FAILED", e.message, null) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }
}
