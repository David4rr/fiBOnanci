package com.fibonanci.app.fibonanci_app

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

class FibonanciNotificationListener : NotificationListenerService() {

    companion object {
        private const val TAG = "FibonanciNL"
        const val ACTION_NEW_NOTIFICATION = "com.fibonanci.app.fibonanci_app.ACTION_NEW_NOTIFICATION"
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
            "\\b(pembayaran\\s+(?:qris|qr|berhasil|sebesar|rp|idr)|berhasil\\s+(?:bayar|transfer|kirim|membayar|top\\s*up)|kirim\\s+uang.*?\\bberhasil|transaksi\\s+.*?\\bberhasil|pembelian\\s+.*?\\bberhasil|transfer\\s+(?:masuk|keluar|berhasil)|dana\\s+masuk|uang\\s+masuk|terdebit|debit\\s+rekening|kredit\\s+rekening|menerima\\s+(?:transfer|dana|uang)|payment\\s+(?:successful|completed)|received)\\b",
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
        var isListenerConnected: Boolean = false

        private fun logWarnDebug(context: Context, msg: String, error: Throwable? = null) {
            val isDebug = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
            if (isDebug) Log.w(TAG, if (error != null) "$msg (${error.javaClass.simpleName})" else msg)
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
        val store = NotificationListenerStore.get(applicationContext)
        val isGmail = GMAIL_PACKAGES.any { it.equals(pkg, ignoreCase = true) }
        val allowedSet = store.getEffectiveWhitelist()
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

        val queueId = "${sbn.postTime}_${java.util.UUID.randomUUID().toString().substring(0, 8)}"
        val payload = mapOf<String, Any>(
            "queueId" to queueId,
            "package" to pkg,
            "title" to title,
            "text" to text,
            "timestamp" to sbn.postTime
        )
        val enqueued = store.enqueuePending(queueId, payload, sbn.postTime)
        if (enqueued && store.isAppForeground()) {
            try {
                applicationContext.sendBroadcast(
                    Intent(ACTION_NEW_NOTIFICATION).setPackage(applicationContext.packageName)
                )
            } catch (e: RuntimeException) {
                logWarnDebug(applicationContext, "Broadcast notify skipped; retained in queue", e)
            }
        }
    }
}
