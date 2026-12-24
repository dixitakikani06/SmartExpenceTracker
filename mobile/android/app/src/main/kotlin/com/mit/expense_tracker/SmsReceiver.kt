package com.mit.expense_tracker

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.provider.Telephony

/**
 * Hears every incoming SMS. Messages from business senders (banks, UPI apps) are handed
 * to the app at once: to the open screen if there is one, otherwise to [SmsUploadWorker].
 * Messages from phone numbers (people) are ignored here and never leave the phone.
 */
class SmsReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return

        // One long SMS arrives in parts; join them per sender.
        val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
        val receivedAt = System.currentTimeMillis()
        val messages = parts
            .filter { !it.originatingAddress.isNullOrBlank() }
            .groupBy { it.originatingAddress!! }
            .filterKeys(::isBusinessSender)
            .map { (sender, pieces) ->
                ReceivedSms(sender, pieces.joinToString("") { it.messageBody ?: "" }, receivedAt)
            }
            .filter { it.body.isNotBlank() }
        if (messages.isEmpty()) return

        if (!SmsEvents.deliver(messages)) SmsUploadWorker.enqueue(context, messages)
    }

    /** "VM-HDFCBK" or "HDFCBK", not "+91 98765 43210". The app filters again in Dart. */
    private fun isBusinessSender(sender: String): Boolean = !sender.trim().matches(Regex("^\\+?[0-9\\s-]+$"))
}

data class ReceivedSms(val sender: String, val body: String, val receivedAt: Long) {
    fun toMap(): Map<String, Any> = mapOf("address" to sender, "body" to body, "date" to receivedAt)
}
