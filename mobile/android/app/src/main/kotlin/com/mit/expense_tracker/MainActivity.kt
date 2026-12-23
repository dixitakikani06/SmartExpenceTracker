package com.mit.expense_tracker

import android.Manifest
import android.content.pm.PackageManager
import android.provider.Telephony
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Exposes the SMS inbox to Dart over a method channel.
 * Reading happens on a background thread; results are posted back on the main thread.
 */
class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.mit.expense_tracker/sms"
    private val io = Executors.newSingleThreadExecutor()
    private val smsPermissionRequest = 4711
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != smsPermissionRequest) return

        val result = pendingPermissionResult ?: return
        pendingPermissionResult = null
        val status = when {
            grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED -> "granted"
            // No rationale after a denial means "Don't ask again" was chosen.
            !shouldShowRequestPermissionRationale(Manifest.permission.READ_SMS) -> "permanentlyDenied"
            else -> "denied"
        }
        result.success(status)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestPermission" -> {
                    if (checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED) {
                        result.success("granted")
                    } else if (pendingPermissionResult != null) {
                        result.error("BUSY", "A permission request is already open", null)
                    } else {
                        pendingPermissionResult = result
                        requestPermissions(arrayOf(Manifest.permission.READ_SMS), smsPermissionRequest)
                    }
                }
                "readInbox" -> {
                    if (checkSelfPermission(Manifest.permission.READ_SMS)
                        != PackageManager.PERMISSION_GRANTED
                    ) {
                        result.error("PERMISSION_DENIED", "READ_SMS permission not granted", null)
                        return@setMethodCallHandler
                    }

                    val since = (call.argument<Number>("sinceMillis") ?: 0L).toLong()
                    val limit = (call.argument<Number>("limit") ?: 5000).toInt()

                    io.execute {
                        try {
                            val messages = readInbox(since, limit)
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

    /** Inbox messages received after [sinceMillis], oldest first. */
    private fun readInbox(sinceMillis: Long, limit: Int): List<Map<String, Any?>> {
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE,
        )
        val messages = ArrayList<Map<String, Any?>>()

        contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            projection,
            "${Telephony.Sms.DATE} > ?",
            arrayOf(sinceMillis.toString()),
            "${Telephony.Sms.DATE} ASC",
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(Telephony.Sms._ID)
            val addressCol = cursor.getColumnIndexOrThrow(Telephony.Sms.ADDRESS)
            val bodyCol = cursor.getColumnIndexOrThrow(Telephony.Sms.BODY)
            val dateCol = cursor.getColumnIndexOrThrow(Telephony.Sms.DATE)

            while (cursor.moveToNext() && messages.size < limit) {
                messages.add(
                    mapOf(
                        "id" to cursor.getLong(idCol),
                        "address" to cursor.getString(addressCol),
                        "body" to cursor.getString(bodyCol),
                        "date" to cursor.getLong(dateCol),
                    )
                )
            }
        }
        return messages
    }

    override fun onDestroy() {
        io.shutdown()
        super.onDestroy()
    }
}
