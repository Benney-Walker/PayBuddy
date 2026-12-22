package com.bynexlabs.pay_buddy

import android.accessibilityservice.AccessibilityService
import android.os.Bundle
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Reads the phone app's USSD pop-ups and types menu answers into them.
 *
 * Privacy rules, kept on purpose:
 * - It does nothing unless PayBuddy has started a USSD session
 *   ([UssdBridge.sessionActive]), and only looks at the phone / telephony
 *   app's windows.
 * - It reads the pop-up's message only. It never reads what is typed in the
 *   input box, so the agent's PIN never reaches the app.
 */
class UssdAccessibilityService : AccessibilityService() {

    private var lastText: String? = null

    /** The input box of the last pop-up read, so reply() needn't look again. */
    private var lastInput: AccessibilityNodeInfo? = null

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onInterrupt() {}

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || !UssdBridge.sessionActive) return
        val pkg = event.packageName?.toString() ?: return
        if (!isTelephonyPackage(pkg)) return

        when (event.eventType) {
            AccessibilityEvent.TYPE_VIEW_CLICKED -> {
                // Send / OK / Cancel pressed (by the agent or by us): the
                // pop-up is going away.
                if (event.className?.toString()?.contains("Button") == true) {
                    lastText = null
                    lastInput = null
                    UssdBridge.emitClosed(cancelled = isCancelButton(event))
                }
            }
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED,
            AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED -> readDialog(event.source)
        }
    }

    private fun readDialog(source: AccessibilityNodeInfo?) {
        val root = dialogRoot(source) ?: return
        // Every node read is a call into the phone app, so the pop-up is
        // walked once per event and its input box kept for reply().
        val scan = scan(root)
        val text = scan.text ?: return
        if (isProgressText(text)) return
        if (text == lastText) return
        lastText = text
        lastInput = scan.input
        // Answer from the plan right here: no trip through Flutter.
        val answered = if (scan.input != null) autoReply(text) else null
        UssdBridge.emitScreen(text, scan.input != null, answered)
    }

    /**
     * Types the plan's next answer when [text] is the screen it expects.
     * Like the Flutter engine, only the first screen may match a later step
     * (a short-cut dial code). Returns what was typed, or null.
     */
    private fun autoReply(text: String): String? {
        val plan = UssdBridge.plan
        var i = UssdBridge.planNext
        if (i >= plan.size || text == UssdBridge.planAnsweredText) return null
        val screen = normalize(text)
        fun matches(step: UssdBridge.AutoReply) = step.expect.all { screen.contains(normalize(it)) }
        if (!matches(plan[i])) {
            if (i != 0) return null
            i = plan.indexOfFirst(::matches)
            if (i < 0) return null
        }
        val answer = plan[i].reply
        UssdBridge.planNext = i + 1
        UssdBridge.planAnsweredText = text
        if (!reply(answer)) {
            // Leave it to Flutter, which stops the flow.
            UssdBridge.planNext = plan.size
            return null
        }
        return answer
    }

    /** The pressed button is the pop-up's Cancel (its label, never the input box). */
    private fun isCancelButton(event: AccessibilityEvent): Boolean {
        if (event.source?.viewIdResourceName == "android:id/button2") return true
        val label = event.text.joinToString(" ").trim()
        return CANCEL_WORDS.any { it.equals(label, ignoreCase = true) }
    }

    private fun isTelephonyNode(node: AccessibilityNodeInfo): Boolean =
        isTelephonyPackage(node.packageName?.toString() ?: "")

    /** The USSD pop-up's root: the active window, else the event's own window. */
    private fun dialogRoot(source: AccessibilityNodeInfo?): AccessibilityNodeInfo? {
        rootInActiveWindow?.let { if (isTelephonyPackage(it.packageName?.toString() ?: "")) return it }
        var node = source ?: return null
        while (true) node = node.parent ?: break
        return node.takeIf { isTelephonyPackage(it.packageName?.toString() ?: "") }
    }

    /**
     * Types [answer] in the pop-up's box and presses Send. Only ever types
     * into a phone (USSD) window: if another app is in front, it does nothing.
     */
    fun reply(answer: String): Boolean {
        val root = dialogRoot(lastInput) ?: return false
        val input = lastInput?.takeIf { it.refresh() && it.isEditable && isTelephonyNode(it) }
            ?: findInput(root) ?: return false
        val args = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, answer)
        }
        if (!input.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, args)) return false
        val send = findButton(root, "android:id/button1", SEND_WORDS) ?: return false
        lastText = null
        lastInput = null
        return send.performAction(AccessibilityNodeInfo.ACTION_CLICK)
    }

    /** Presses Cancel, or OK when there is no Cancel, or Back. */
    fun dismiss() {
        val root = dialogRoot(lastInput)
        val button = root?.let {
            findButton(it, "android:id/button2", CANCEL_WORDS)
                ?: findButton(it, "android:id/button1", OK_WORDS)
        }
        lastText = null
        lastInput = null
        if (button == null || !button.performAction(AccessibilityNodeInfo.ACTION_CLICK)) {
            performGlobalAction(GLOBAL_ACTION_BACK)
        }
    }

    private class Scan(val text: String?, val input: AccessibilityNodeInfo?)

    /** The pop-up's message and its input box, from a single walk. */
    private fun scan(root: AccessibilityNodeInfo): Scan {
        // Standard dialogs name their message: then the walk only looks for
        // the box. Phones that draw their own dialog get their text views
        // joined, never an input box (that could hold the PIN) or a button.
        val message = root.findAccessibilityNodeInfosByViewId("android:id/message").firstOrNull()
            ?.text?.toString()?.trim()?.takeIf { it.isNotEmpty() }
        val parts = mutableListOf<String>()
        var input: AccessibilityNodeInfo? = null
        fun walk(node: AccessibilityNodeInfo) {
            if (message != null && input != null) return
            val cls = node.className?.toString() ?: ""
            if (node.isEditable || cls.contains("EditText")) {
                if (input == null) input = node
                return
            }
            if (cls.contains("Button")) return
            if (message == null && cls.contains("TextView")) {
                node.text?.toString()?.trim()?.takeIf { it.isNotEmpty() }?.let(parts::add)
            }
            for (i in 0 until node.childCount) node.getChild(i)?.let(::walk)
        }
        walk(root)
        return Scan(message ?: parts.joinToString("\n").trim().ifEmpty { null }, input)
    }

    private fun findInput(node: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        if (node.isEditable || node.className?.toString()?.contains("EditText") == true) return node
        for (i in 0 until node.childCount) {
            node.getChild(i)?.let { child -> findInput(child)?.let { return it } }
        }
        return null
    }

    private fun findButton(root: AccessibilityNodeInfo, id: String, words: List<String>): AccessibilityNodeInfo? {
        root.findAccessibilityNodeInfosByViewId(id).firstOrNull { it.isClickable }?.let { return it }
        for (w in words) {
            root.findAccessibilityNodeInfosByText(w).firstOrNull {
                it.isClickable && it.className?.toString()?.contains("Button") == true &&
                    it.text?.toString()?.equals(w, ignoreCase = true) == true
            }?.let { return it }
        }
        return null
    }

    companion object {
        @Volatile
        var instance: UssdAccessibilityService? = null
            private set

        private val SEND_WORDS = listOf("Send", "Reply", "OK", "Ok")
        private val CANCEL_WORDS = listOf("Cancel", "Dismiss")
        private val OK_WORDS = listOf("OK", "Ok", "Close")

        fun isTelephonyPackage(pkg: String): Boolean {
            val p = pkg.lowercase()
            return p == "com.android.phone" || p.contains("telephony") || p.contains("telecom") ||
                p.contains("ussd") || p.contains("stk") || p.endsWith(".phone")
        }

        fun normalize(s: String): String = s.lowercase().replace(Regex("\\s+"), " ").trim()

        fun isProgressText(text: String): Boolean =
            Regex("ussd code running|running ussd|please wait|sending|loading", RegexOption.IGNORE_CASE)
                .containsMatchIn(text) && text.length < 40
    }
}
