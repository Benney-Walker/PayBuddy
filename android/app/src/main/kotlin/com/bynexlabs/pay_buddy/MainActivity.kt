package com.bynexlabs.pay_buddy

import android.Manifest
import android.app.KeyguardManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.CancellationSignal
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
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "paybuddy/ussd").setStreamHandler(UssdBridge)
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
                "dial" -> {
                    val code = call.argument<String>("code")!!
                    val slot = call.argument<Int>("slot")
                    val plan = call.argument<List<Map<String, Any?>>>("plan").orEmpty().mapNotNull { m ->
                        val expect = (m["expect"] as? List<*>)?.filterIsInstance<String>() ?: return@mapNotNull null
                        val reply = m["reply"] as? String ?: return@mapNotNull null
                        UssdBridge.AutoReply(expect, reply)
                    }
                    result.success(dial(code, slot, plan))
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
                    UssdBridge.endSession()
                    result.success(null)
                }
                "pickContact" -> pickContact(result)
                "isDeviceSecure" -> result.success(keyguard().isDeviceSecure)
                "authenticate" -> authenticate(call.argument<String>("title") ?: "PayBuddy", result)
                "openSecuritySettings" -> {
                    startActivity(Intent(Settings.ACTION_SECURITY_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    result.success(null)
                }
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

    /**
     * Full screen without the phone's bottom buttons (Ben, 23 Dec): the
     * navigation bar hides while PayBuddy is in front and slides back for a
     * moment when the agent swipes up from the bottom edge. The top status
     * bar (time, battery, signal) stays. Set again whenever the app gets
     * focus back, e.g. after a USSD pop-up or another app.
     */
    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideNavigationBar()
    }

    override fun onResume() {
        super.onResume()
        hideNavigationBar()
    }

    private fun hideNavigationBar() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.let {
                it.systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                it.hide(WindowInsets.Type.navigationBars())
            }
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                    View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                    View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                )
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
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
    private fun dial(code: String, slot: Int?, plan: List<UssdBridge.AutoReply>): Boolean {
        if (checkSelfPermission(Manifest.permission.CALL_PHONE) != PackageManager.PERMISSION_GRANTED) {
            throw SecurityException("Phone calls permission is off")
        }
        UssdBridge.startSession(plan)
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

    private fun keyguard() = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager

    private var pendingAuth: MethodChannel.Result? = null

    /**
     * The phone's own lock: fingerprint or face where set up, else (or on
     * request) the screen-lock PIN, pattern or password. PayBuddy never
     * sees any of them, only whether the agent passed.
     */
    private fun authenticate(title: String, result: MethodChannel.Result) {
        if (!keyguard().isDeviceSecure) {
            result.success(false)
            return
        }
        pendingAuth?.success(false)
        pendingAuth = result
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val builder = BiometricPrompt.Builder(this)
                .setTitle(title)
                .setSubtitle("Use your fingerprint or phone PIN")
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                builder.setAllowedAuthenticators(
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL
                )
            } else {
                @Suppress("DEPRECATION")
                builder.setDeviceCredentialAllowed(true)
            }
            builder.build().authenticate(
                CancellationSignal(),
                mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) = finishAuth(true)
                    override fun onAuthenticationError(code: Int, msg: CharSequence?) = finishAuth(false)
                },
            )
        } else {
            @Suppress("DEPRECATION")
            val intent = keyguard().createConfirmDeviceCredentialIntent(title, "Use your phone PIN, pattern or password")
            if (intent == null) {
                finishAuth(true)
            } else {
                @Suppress("DEPRECATION")
                startActivityForResult(intent, REQ_AUTH)
            }
        }
    }

    private fun finishAuth(ok: Boolean) {
        pendingAuth?.success(ok)
        pendingAuth = null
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
        if (requestCode == REQ_AUTH) {
            finishAuth(resultCode == RESULT_OK)
            return
        }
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
        private const val REQ_AUTH = 4714
    }
}
