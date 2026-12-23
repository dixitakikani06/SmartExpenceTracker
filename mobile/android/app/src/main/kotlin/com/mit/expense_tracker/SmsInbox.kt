package com.mit.expense_tracker

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.provider.Telephony

/** Reading the SMS inbox, shared by the app screen and background work. */
object SmsInbox {
    /** Reading old SMS and hearing about new ones; Android grants them together (one "SMS" group). */
    val permissions = arrayOf(Manifest.permission.READ_SMS, Manifest.permission.RECEIVE_SMS)

    fun hasPermission(context: Context): Boolean =
        permissions.all { context.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    /** Inbox messages received after [sinceMillis], oldest first. */
    fun read(context: Context, sinceMillis: Long, limit: Int): List<Map<String, Any?>> {
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE,
        )
        val messages = ArrayList<Map<String, Any?>>()

        context.contentResolver.query(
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
}
