package com.mit.expense_tracker

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Passes new bank SMS to the app screen while it is in front.
 * Dart listens on [CHANNEL]; [MainActivity] reports when the screen is visible.
 */
object SmsEvents : EventChannel.StreamHandler {
    const val CHANNEL = "com.mit.expense_tracker/sms_events"

    private val main = Handler(Looper.getMainLooper())
    @Volatile private var sink: EventChannel.EventSink? = null
    @Volatile var screenVisible = false

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    /** Returns false when nobody is looking, so the caller uploads in the background instead. */
    fun deliver(messages: List<ReceivedSms>): Boolean {
        val target = sink
        if (target == null || !screenVisible) return false
        val payload = messages.map { it.toMap() }
        main.post { target.success(payload) }
        return true
    }
}
