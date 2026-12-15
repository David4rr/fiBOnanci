package com.fibonanci.app.fibonanci_app

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.content.pm.ApplicationInfo
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.security.GeneralSecurityException
import java.util.UUID

class FibonanciNotificationListener : NotificationListenerService() {

    companion object {
        private const val TAG = "FibonanciNL"
        private const val PREFS_NAME = "fibonanci_notification_prefs"
        private const val KEY_PENDING = "pending_notifications"
        private const val KEY_DYNAMIC_WHITELIST = "dynamic_whitelist"
        private const val MAX_PENDING_SIZE = 200
        private val queueLock = Any()
        private val GMAIL_PACKAGES = setOf("com.google.android.gm", "com.google.android.gm.lite")
        private val OTP_HARD_DROP_REGEX = Regex(
            "\\b(kode\\s+otp|otp|kode\\s+verifikasi|verification\\s+code|passcode|kata\\s+sandi|password|cvv|cvc)\\b",
            RegexOption.IGNORE_CASE
        )
        private val COMPLETED_RECEIPT_REGEX = Regex(
            "(?:rp\\.?|idr)\\s*[0-9]",
            RegexOption.IGNORE_CASE
        )
        private val COMPLETED_VERB_REGEX = Regex(
            "\\b(pembayaran\\s+(?:qris|qr|berhasil|sebesar|rp|idr)|berhasil\\s+(?:bayar|transfer|kirim|membayar|top\\s*up)|transfer\\s+(?:masuk|keluar|berhasil)|dana\\s+masuk|uang\\s+masuk|terdebit|debit\\s+rekening|kredit\\s+rekening|menerima\\s+(?:transfer|dana|uang)|payment\\s+(?:successful|completed)|received)\\b",
            RegexOption.IGNORE_CASE
        )
        private val SECURITY_FOOTER_REGEX = Regex(
            "(?:\\.\\s*|\\n\\s*|\\s+-\\s+)(?:(?:waspada|hati-hati)\\s+penipuan|beware\\s+of\\s+fraud|jangan\\s+(?:pernah\\s+)?(?:berikan|bagikan|kasih)\\s+(?:kode\\s+)?(?:otp|pin|password|kata\\s+sandi)|never\\s+share\\s+(?:your\\s+)?(?:otp|pin|password|passcode))[\\s\\S]*$",
            RegexOption.IGNORE_CASE
        )
        private val BANK_EMAIL_REGEX = Regex(
            "\\b(livin'?|mandiri|bca|mybca|klikbca|blu|bcadigital|bni|wondr|bri|brimo|seabank|sea\\s?bank|jago|bsi|byond|cimb|octo|permata|danamon|d-bank|jenius|btpn|neobank|superbank|krom|allobank|allo\\s+bank|line\\s+bank|bank\\s+saqu|flip|gopay|ovo|dana\\s+indonesia|saldo\\s+dana|shopeepay|linkaja)\\b",
            RegexOption.IGNORE_CASE
        )
        private val AMOUNT_HINT_REGEX = Regex(
            "\\b(rp\\.?|idr|transaksi|transfer|pembayaran|qris|resi|berhasil)\\b",
            RegexOption.IGNORE_CASE
        )

        val WHITELIST = setOf(
            "id.co.bankbkemobile.digitalbank", "com.sea.bank", "com.seabank.id",
            "com.bca", "com.bca.mobile", "com.bca.mybca", "com.bca.mybca.omni.android",
            "com.bcadigital.blu", "id.co.bcadigital.blu",
            "com.bankmandiri.livin", "id.bmri.livin", "com.bankmandiri.mandirionline",
            "com.bankjago.app", "com.jago.digitalBanking", "com.jago.digitalbanking", "id.co.bankjago",
            "id.co.bri.brimo", "com.bri.brimo",
            "id.co.bni.wondr", "id.bni.wondr", "src.com.bni",
            "com.bsi.mobile", "id.co.bankbsi.bsimobile", "co.id.bankbsi.superapp",
            "com.bankneo.neobank", "com.bnc.finance", "id.co.bankneo.neobank",
            "com.btpn.dc", "id.co.btpn.jenius",
            "id.allobank.mobile", "com.alloapp.yump", "com.allobank.allobank",
            "com.linecorp.linebankid", "id.co.linebank", "com.kebhana.linebank",
            "id.co.superbank.retail", "id.co.bankfama.superbank", "com.superbank.app",
            "cimb.octomobile.android", "id.co.cimbniaga.mobile.android",
            "com.bankpermata.mobile", "net.myinfosys.PermataMobileX", "id.co.permatabank.permatame",
            "com.danamon.dbank", "com.danamon.dbankpro", "id.co.danamon.dbankpro",
            "id.krom.bank", "com.krombank.id", "id.co.krombank",
            "id.banksaqu.app", "com.banksaqu.id", "id.flip",
            "ovo.id", "id.ovo", "com.gojek.app", "com.gojek.gopay",
            "id.dana", "com.dana", "com.shopee.id", "com.shopeepay.id",
            "com.telkom.mwallet", "id.linkaja"
        )

        @Volatile
        var isAppForeground: Boolean = false

        @Volatile
        var isListenerConnected: Boolean = false

        @Volatile
        var liveNotificationListener: ((Map<String, Any>) -> Unit)? = null

        private fun logWarnDebug(context: Context, msg: String, error: Throwable? = null) {
            val isDebug = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
            if (isDebug) Log.w(TAG, if (error != null) "$msg (${error.javaClass.simpleName})" else msg)
        }

        fun setDynamicWhitelist(context: Context, packages: List<String>) {
            synchronized(queueLock) {
                val encrypted = try {
                    SecurityVaultHelper.encryptString(JSONArray(packages).toString())
                } catch (e: GeneralSecurityException) {
                    logWarnDebug(context, "Failed encrypting dynamic whitelist", e)
                    return
                }
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit().putString(KEY_DYNAMIC_WHITELIST, encrypted).commit()
            }
        }

        /** Returns explicit synced whitelist, or canonical [WHITELIST] only before first sync. */
        fun getEffectiveWhitelist(context: Context): Set<String> {
            synchronized(queueLock) {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                if (!prefs.contains(KEY_DYNAMIC_WHITELIST)) return WHITELIST
                val rawString = prefs.getString(KEY_DYNAMIC_WHITELIST, null) ?: return emptySet()
                return try {
                    val jsonString = SecurityVaultHelper.decryptString(rawString)
                    val jsonArray = JSONArray(jsonString)
                    buildSet {
                        for (i in 0 until jsonArray.length()) {
                            val p = jsonArray.optString(i).trim()
                            if (p.isNotEmpty()) add(p)
                        }
                    }
                } catch (e: GeneralSecurityException) {
                    logWarnDebug(context, "Unreadable encrypted dynamic whitelist cleared", e)
                    prefs.edit().remove(KEY_DYNAMIC_WHITELIST).commit()
                    emptySet()
                } catch (e: JSONException) {
                    logWarnDebug(context, "Corrupted dynamic whitelist cleared", e)
                    prefs.edit().remove(KEY_DYNAMIC_WHITELIST).commit()
                    emptySet()
                }
            }
        }

        private fun readQueueLocked(context: Context): JSONArray {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val rawString = prefs.getString(KEY_PENDING, null) ?: return JSONArray()
            return try {
                JSONArray(SecurityVaultHelper.decryptString(rawString))
            } catch (e: GeneralSecurityException) {
                logWarnDebug(context, "Unreadable encrypted pending queue reset", e)
                prefs.edit().remove(KEY_PENDING).commit()
                JSONArray()
            } catch (e: JSONException) {
                logWarnDebug(context, "Corrupted pending queue reset", e)
                prefs.edit().remove(KEY_PENDING).commit()
                JSONArray()
            }
        }

        private fun writeQueueLocked(context: Context, array: JSONArray) {
            val encrypted = try {
                SecurityVaultHelper.encryptString(array.toString())
            } catch (e: GeneralSecurityException) {
                logWarnDebug(context, "Failed encrypting pending notification queue", e)
                return
            }
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            if (!prefs.edit().putString(KEY_PENDING, encrypted).commit()) {
                logWarnDebug(context, "Failed to commit pending notification queue")
            }
        }

        private fun enqueuePending(context: Context, payload: Map<String, Any>) {
            synchronized(queueLock) {
                val array = readQueueLocked(context)
                while (array.length() >= MAX_PENDING_SIZE) array.remove(0)
                array.put(JSONObject(payload))
                writeQueueLocked(context, array)
            }
        }

        fun peekPending(context: Context): List<Map<String, Any>> = synchronized(queueLock) {
            val array = readQueueLocked(context)
            buildList(array.length()) {
                for (i in 0 until array.length()) {
                    val obj = array.optJSONObject(i) ?: continue
                    val map = LinkedHashMap<String, Any>(obj.length())
                    val keys = obj.keys()
                    while (keys.hasNext()) {
                        val key = keys.next()
                        val value = obj.opt(key)
                        if (value != null && value !== JSONObject.NULL) map[key] = value
                    }
                    add(map)
                }
            }
        }

        fun ackPending(context: Context, queueIds: Set<String>) {
            if (queueIds.isEmpty()) return
            synchronized(queueLock) {
                val array = readQueueLocked(context)
                val remaining = JSONArray()
                for (i in 0 until array.length()) {
                    val obj = array.optJSONObject(i) ?: continue
                    val qid = obj.optString("queueId", "")
                    if (qid.isEmpty() || !queueIds.contains(qid)) remaining.put(obj)
                }
                writeQueueLocked(context, remaining)
            }
        }

        fun pendingCount(context: Context): Int = synchronized(queueLock) {
            readQueueLocked(context).length()
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        isListenerConnected = true
    }

    override fun onListenerDisconnected() {
        isListenerConnected = false
        super.onListenerDisconnected()
        try {
            requestRebind(ComponentName(applicationContext, FibonanciNotificationListener::class.java))
        } catch (e: SecurityException) {
            logWarnDebug(applicationContext, "Listener rebind denied", e)
        } catch (e: IllegalStateException) {
            logWarnDebug(applicationContext, "Listener rebind rejected", e)
        }
    }

    private fun extractBodyText(sbn: StatusBarNotification, extras: android.os.Bundle): String {
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim()
        val normalText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim()
        if (!bigText.isNullOrEmpty() && !normalText.isNullOrEmpty() && !bigText.contains(normalText, ignoreCase = true)) {
            return "$normalText. $bigText"
        }
        val textLines = extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)
            ?.mapNotNull { it?.toString()?.trim() }
            ?.filter { it.isNotEmpty() }
            ?.joinToString(" ")
        return listOf(
            bigText,
            normalText,
            textLines,
            extras.getCharSequence(Notification.EXTRA_SUB_TEXT)?.toString()?.trim(),
            extras.getCharSequence(Notification.EXTRA_INFO_TEXT)?.toString()?.trim(),
            sbn.notification.tickerText?.toString()?.trim()
        ).firstOrNull { !it.isNullOrEmpty() } ?: ""
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        super.onNotificationPosted(sbn)
        if (sbn == null) return
        val flags = sbn.notification.flags
        if ((flags and Notification.FLAG_GROUP_SUMMARY) != 0) return
        if ((flags and Notification.FLAG_ONGOING_EVENT) != 0) return

        val pkg = sbn.packageName ?: return
        val isGmail = GMAIL_PACKAGES.any { it.equals(pkg, ignoreCase = true) }
        val allowedSet = getEffectiveWhitelist(applicationContext)
        if (!isGmail && allowedSet.none { it.equals(pkg, ignoreCase = true) }) return

        val extras = sbn.notification.extras ?: return
        val title = (extras.getCharSequence(Notification.EXTRA_TITLE)
            ?: extras.getCharSequence(Notification.EXTRA_TITLE_BIG))?.toString()?.trim() ?: ""
        val text = extractBodyText(sbn, extras)
        if (title.isEmpty() && text.isEmpty()) return
        if (!title.any { it.isDigit() } && !text.any { it.isDigit() }) return

        val combined = "$title $text"
        val isReceiptShape = COMPLETED_RECEIPT_REGEX.containsMatchIn(combined) &&
            COMPLETED_VERB_REGEX.containsMatchIn(combined)
        val securityTarget = if (isReceiptShape) SECURITY_FOOTER_REGEX.replace(combined, "") else combined
        if (OTP_HARD_DROP_REGEX.containsMatchIn(securityTarget)) return
        if (isGmail && (!BANK_EMAIL_REGEX.containsMatchIn(combined) || !AMOUNT_HINT_REGEX.containsMatchIn(combined))) {
            return
        }

        val queueId = "${sbn.postTime}_${UUID.randomUUID().toString().substring(0, 8)}"
        val payload = mapOf<String, Any>(
            "queueId" to queueId,
            "package" to pkg,
            "title" to title,
            "text" to text,
            "timestamp" to sbn.postTime
        )
        enqueuePending(applicationContext, payload)

        val listener = liveNotificationListener
        if (isAppForeground && listener != null) {
            try {
                listener.invoke(payload)
            } catch (e: RuntimeException) {
                logWarnDebug(applicationContext, "Live emit skipped; retained in persistent queue", e)
            }
        }
    }
}
