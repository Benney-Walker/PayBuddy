package com.bynexlabs.pay_buddy

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/** Passes USSD pop-ups from the Accessibility Service to Flutter. */
object UssdBridge : EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null

    /** True between PayBuddy dialling and Flutter ending the session. */
    @Volatile
    var sessionActive = false

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    fun emitScreen(text: String, hasInput: Boolean) =
        emit(mapOf("text" to text, "hasInput" to hasInput))

    fun emitClosed() = emit(mapOf("text" to "", "hasInput" to false))

    private fun emit(event: Map<String, Any>) {
        main.post { sink?.success(event) }
    }
}
