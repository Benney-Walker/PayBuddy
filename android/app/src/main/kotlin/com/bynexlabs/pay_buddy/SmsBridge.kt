package com.bynexlabs.pay_buddy

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import io.flutter.plugin.common.EventChannel

/**
 * MobileMoney SMS, read on the phone only, so the float stays in step with
 * transactions made outside the app. Nothing is sent anywhere.
 *
 * While the app is open, a receiver tells Flutter that a MobileMoney SMS came
 * in; Flutter then reads the inbox from the last message it handled. When
 * the app was closed, Flutter reads the inbox the next time it opens.
 */
class SmsBridge(private val context: Context) : EventChannel.StreamHandler {

    private var sink: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())

    private val receiver = object : BroadcastReceiver() {
        override fun onReceive(c: Context, intent: Intent) {
            if (intent.action != Telephony.Sms.Intents.SMS_RECEIVED_ACTION) return
            val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
            if (parts.any { isMomo(it.originatingAddress) }) main.post { sink?.success(null) }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        onCancel(null)
        sink = events
        val filter = IntentFilter(Telephony.Sms.Intents.SMS_RECEIVED_ACTION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(receiver, filter, Manifest.permission.BROADCAST_SMS, null, Context.RECEIVER_EXPORTED)
        } else {
            context.registerReceiver(receiver, filter, Manifest.permission.BROADCAST_SMS, null)
        }
    }

    override fun onCancel(arguments: Any?) {
        sink = null
        try {
            context.unregisterReceiver(receiver)
        } catch (_: IllegalArgumentException) {
        }
    }

    fun hasPermission(): Boolean =
        context.checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED &&
            context.checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED

    /** MobileMoney SMS in the inbox received after [since] (epoch ms), oldest first. */
    fun read(since: Long): List<Map<String, Any?>> {
        if (!hasPermission()) return emptyList()
        val out = mutableListOf<Map<String, Any?>>()
        context.contentResolver.query(
            Telephony.Sms.Inbox.CONTENT_URI,
            arrayOf(Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE),
            "${Telephony.Sms.DATE} > ? AND ${Telephony.Sms.ADDRESS} LIKE ?",
            arrayOf(since.toString(), "%mobilemoney%"),
            "${Telephony.Sms.DATE} ASC",
        )?.use { c ->
            while (c.moveToNext() && out.size < 500) {
                out.add(mapOf("sender" to c.getString(0), "body" to (c.getString(1) ?: ""), "at" to c.getLong(2)))
            }
        }
        return out
    }

    companion object {
        fun isMomo(address: String?): Boolean = address?.contains("mobilemoney", ignoreCase = true) == true
    }
}
