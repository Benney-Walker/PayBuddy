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

    /** One menu answer to type the moment a pop-up showing [expect] appears. */
    class AutoReply(val expect: List<String>, val reply: String)

    /**
     * Menu answers for this session, in order, all before the PIN step.
     * The Accessibility Service types them itself, without waiting for
     * Flutter, so menus are answered as fast as they show.
     */
    @Volatile
    var plan: List<AutoReply> = emptyList()

    /** Index in [plan] of the next answer. */
    @Volatile
    var planNext = 0

    /** The pop-up text last answered from the plan, so it's never answered twice. */
    @Volatile
    var planAnsweredText: String? = null

    fun startSession(steps: List<AutoReply>) {
        plan = steps
        planNext = 0
        planAnsweredText = null
        sessionActive = true
    }

    fun endSession() {
        sessionActive = false
        plan = emptyList()
        planNext = 0
        planAnsweredText = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    fun emitScreen(text: String, hasInput: Boolean, answered: String? = null) =
        emit(
            if (answered == null) mapOf("text" to text, "hasInput" to hasInput)
            else mapOf("text" to text, "hasInput" to hasInput, "answered" to answered)
        )

    fun emitClosed(cancelled: Boolean = false) =
        emit(mapOf("text" to "", "hasInput" to false, "cancelled" to cancelled))

    private fun emit(event: Map<String, Any>) {
        main.post { sink?.success(event) }
    }
}
