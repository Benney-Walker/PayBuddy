package com.bynexlabs.pay_buddy

import android.Manifest
import android.annotation.SuppressLint
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.ContactsContract
import android.provider.Settings
import android.telecom.PhoneAccountHandle
import android.telecom.TelecomManager
import android.telephony.SubscriptionManager
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The native side of PayBuddy, kept small: dialling on the chosen SIM, the
 * SIM list, Accessibility Service checks and the contact picker. Everything
 * else is in Flutter.
 */
class MainActivity : FlutterActivity() {

    private var pendingContact: MethodChannel.Result? = null
    private var pendingPermission: MethodChannel.Result? = null
    private var pendingSms: MethodChannel.Result? = null
    private lateinit var sms: SmsBridge

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "paybuddy/ussd").setStreamHandler(UssdBridge)
        sms = SmsBridge(applicationContext)
        EventChannel(messenger, "paybuddy/sms").setStreamHandler(sms)
        MethodChannel(messenger, "paybuddy/native").setMethodCallHandler(::onCall)
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "isAccessibilityOn" -> result.success(isAccessibilityOn())
                "openAccessibilitySettings" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(null)
                }
                "openAppSettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    )
                    result.success(null)
                }
                "hasCallPermission" -> result.success(hasCallPermission())
                "requestCallPermission" -> requestCallPermission(result)
                "listSims" -> result.success(listSims())
                "hasSmsPermission" -> result.success(sms.hasPermission())
                "requestSmsPermission" -> requestSmsPermission(result)
                "readMomoSms" -> {
                    val since = (call.argument<Number>("since") ?: 0).toLong()
                    result.success(sms.read(since))
                }
                "dial" -> {
                    val code = call.argument<String>("code")!!
                    val slot = call.argument<Int>("slot")
                    result.success(dial(code, slot))
                }
                "reply" -> {
                    val service = UssdAccessibilityService.instance
                    result.success(service?.reply(call.argument<String>("text")!!) ?: false)
                }
                "dismiss" -> {
                    UssdAccessibilityService.instance?.dismiss()
                    result.success(null)
                }
                "endSession" -> {
                    UssdBridge.sessionActive = false
                    result.success(null)
                }
                "pickContact" -> pickContact(result)
                // versionName comes from `version:` in pubspec.yaml (flutter.versionName).
                "appVersion" -> result.success(
                    packageManager.getPackageInfo(packageName, 0).versionName ?: ""
                )
                else -> result.notImplemented()
            }
        } catch (e: SecurityException) {
            result.error("permission", e.message, null)
        } catch (e: Exception) {
            result.error("native", e.message, null)
        }
    }

    private fun isAccessibilityOn(): Boolean {
        val me = ComponentName(this, UssdAccessibilityService::class.java).flattenToString()
        val enabled = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: ""
        val listed = enabled.split(':').any { it.equals(me, ignoreCase = true) }
        return listed && UssdAccessibilityService.instance != null
    }

    private fun hasPhonePermission(): Boolean =
        checkSelfPermission(Manifest.permission.READ_PHONE_STATE) == PackageManager.PERMISSION_GRANTED

    private fun hasCallPermission(): Boolean =
        hasPhonePermission() &&
            checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED

    /** Shows the standard Android permission pop-up for phone calls. */
    private fun requestCallPermission(result: MethodChannel.Result) {
        if (hasCallPermission()) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        val wanted = mutableListOf(Manifest.permission.CALL_PHONE, Manifest.permission.READ_PHONE_STATE)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) wanted.add(Manifest.permission.READ_PHONE_NUMBERS)
        requestPermissions(wanted.toTypedArray(), REQ_PERMISSION)
    }

    /** Standard Android pop-up for reading SMS (only MobileMoney's are used). */
    private fun requestSmsPermission(result: MethodChannel.Result) {
        if (sms.hasPermission()) {
            result.success(true)
            return
        }
        pendingSms?.success(false)
        pendingSms = result
        requestPermissions(arrayOf(Manifest.permission.READ_SMS, Manifest.permission.RECEIVE_SMS), REQ_SMS)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_SMS) {
            pendingSms?.success(sms.hasPermission())
            pendingSms = null
            return
        }
        if (requestCode != REQ_PERMISSION) return
        pendingPermission?.success(hasCallPermission())
        pendingPermission = null
    }

    @SuppressLint("MissingPermission", "HardwareIds")
    private fun listSims(): List<Map<String, Any?>> {
        if (!hasPhonePermission()) return emptyList()
        val sm = getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as SubscriptionManager
        val subs = sm.activeSubscriptionInfoList ?: return emptyList()
        return subs.sortedBy { it.simSlotIndex }.map { info ->
            val number = try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) sm.getPhoneNumber(info.subscriptionId)
                else @Suppress("DEPRECATION") info.number
            } catch (_: Exception) {
                null
            }
            mapOf(
                "slot" to info.simSlotIndex,
                "carrier" to (info.carrierName?.toString()?.takeIf { it.isNotBlank() } ?: info.displayName?.toString()),
                "number" to number,
                "subscriptionId" to info.subscriptionId,
            )
        }
    }

    /** Dials a USSD code on the SIM in [slot] (null = phone's default). */
    @SuppressLint("MissingPermission")
    private fun dial(code: String, slot: Int?): Boolean {
        if (checkSelfPermission(Manifest.permission.CALL_PHONE) != PackageManager.PERMISSION_GRANTED) {
            throw SecurityException("Phone calls permission is off")
        }
        UssdBridge.sessionActive = true
        val uri = Uri.parse("tel:" + Uri.encode(code))
        val tm = getSystemService(Context.TELECOM_SERVICE) as TelecomManager
        val extras = Bundle()
        val handle = slot?.let { accountForSlot(tm, it) }
        if (handle != null) extras.putParcelable(TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE, handle)
        tm.placeCall(uri, extras)
        return true
    }

    @SuppressLint("MissingPermission")
    private fun accountForSlot(tm: TelecomManager, slot: Int): PhoneAccountHandle? {
        if (!hasPhonePermission()) return null
        val accounts = tm.callCapablePhoneAccounts
        if (accounts.isEmpty()) return null
        val sm = getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as SubscriptionManager
        val subId = sm.activeSubscriptionInfoList?.firstOrNull { it.simSlotIndex == slot }?.subscriptionId
        if (subId != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val telephony = getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
            accounts.firstOrNull { telephony.getSubscriptionId(it) == subId }?.let { return it }
        }
        // Older phones: the account id is often the subscription id or the
        // SIM's ICCID; else fall back to the order of the accounts.
        if (subId != null) accounts.firstOrNull { it.id == subId.toString() }?.let { return it }
        return accounts.getOrNull(slot)
    }

    private fun pickContact(result: MethodChannel.Result) {
        pendingContact?.success(null)
        pendingContact = result
        val intent = Intent(Intent.ACTION_PICK, ContactsContract.CommonDataKinds.Phone.CONTENT_URI)
        @Suppress("DEPRECATION")
        startActivityForResult(intent, REQ_CONTACT)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_CONTACT) return
        val result = pendingContact ?: return
        pendingContact = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        val cols = arrayOf(
            ContactsContract.CommonDataKinds.Phone.NUMBER,
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
        )
        contentResolver.query(uri, cols, null, null, null)?.use { c ->
            if (c.moveToFirst()) {
                result.success(mapOf("number" to c.getString(0), "name" to c.getString(1)))
                return
            }
        }
        result.success(null)
    }

    companion object {
        private const val REQ_CONTACT = 4711
        private const val REQ_PERMISSION = 4712
        private const val REQ_SMS = 4713
    }
}
