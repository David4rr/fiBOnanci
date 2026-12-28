package com.fibonanci.app.fibonanci_app

import android.content.Context
import android.content.pm.ApplicationInfo
import android.os.Bundle
import android.util.Log
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.security.GeneralSecurityException

/**
 * Client invoked exclusively from the `:main` UI process to communicate with
 * [NotificationQueueProvider] in the `:listener` process and perform a one-time
 * migration from legacy `SharedPreferences`.
 */
object NotificationQueueClient {
    private const val TAG = "FibonanciNLClient"
    private const val LEGACY_PREFS = "fibonanci_notification_prefs"
    private const val LEGACY_KEY_PENDING = "pending_notifications"
    private const val LEGACY_KEY_WHITELIST = "dynamic_whitelist"

    private fun logWarnDebug(context: Context, msg: String, error: Throwable? = null) {
        val isDebug = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (isDebug) Log.w(TAG, if (error != null) "$msg (${error.javaClass.simpleName})" else msg)
    }

    private fun callProvider(context: Context, method: String, extras: Bundle? = null): Bundle? {
        return try {
            context.contentResolver.call(NotificationQueueProvider.uri(context.packageName), method, null, extras)
        } catch (e: RuntimeException) {
            logWarnDebug(context, "Provider call $method failed", e)
            null
        }
    }

    fun migrateLegacyPrefsIfNeeded(context: Context) {
        val prefs = context.getSharedPreferences(LEGACY_PREFS, Context.MODE_PRIVATE)
        val hasWhitelist = prefs.contains(LEGACY_KEY_WHITELIST)
        val hasPending = prefs.contains(LEGACY_KEY_PENDING)
        if (!hasWhitelist && !hasPending) return

        val extras = Bundle()
        var clearWhitelist = false
        var clearPending = false

        if (hasWhitelist) {
            val raw = prefs.getString(LEGACY_KEY_WHITELIST, null)
            if (raw != null) {
                try {
                    val arr = JSONArray(SecurityVaultHelper.decryptString(raw))
                    val pkgs = ArrayList<String>(arr.length())
                    for (i in 0 until arr.length()) {
                        val p = arr.optString(i).trim()
                        if (p.isNotEmpty()) pkgs.add(p)
                    }
                    extras.putBoolean(NotificationQueueProvider.ARG_HAS_WHITELIST, true)
                    extras.putStringArrayList(NotificationQueueProvider.ARG_PACKAGES, pkgs)
                    clearWhitelist = true
                } catch (e: GeneralSecurityException) {
                    logWarnDebug(context, "Dropping unreadable legacy whitelist", e)
                    clearWhitelist = true
                } catch (e: JSONException) {
                    logWarnDebug(context, "Dropping malformed legacy whitelist", e)
                    clearWhitelist = true
                }
            } else {
                clearWhitelist = true
            }
        }

        if (hasPending) {
            val raw = prefs.getString(LEGACY_KEY_PENDING, null)
            if (raw != null) {
                try {
                    val decrypted = SecurityVaultHelper.decryptString(raw)
                    JSONArray(decrypted)
                    extras.putString(NotificationQueueProvider.ARG_PENDING_JSON, decrypted)
                    clearPending = true
                } catch (e: GeneralSecurityException) {
                    logWarnDebug(context, "Dropping unreadable legacy pending queue", e)
                    clearPending = true
                } catch (e: JSONException) {
                    logWarnDebug(context, "Dropping malformed legacy pending queue", e)
                    clearPending = true
                }
            } else {
                clearPending = true
            }
        }

        val hasPayload = extras.containsKey(NotificationQueueProvider.ARG_HAS_WHITELIST) ||
            extras.containsKey(NotificationQueueProvider.ARG_PENDING_JSON)
        val ok = if (hasPayload) {
            callProvider(context, NotificationQueueProvider.METHOD_MIGRATE_LEGACY, extras)
                ?.getBoolean(NotificationQueueProvider.RES_OK, false) == true
        } else {
            true
        }
        if (ok) {
            val editor = prefs.edit()
            if (clearWhitelist) editor.remove(LEGACY_KEY_WHITELIST)
            if (clearPending) editor.remove(LEGACY_KEY_PENDING)
            editor.commit()
        }
    }

    fun setDynamicWhitelist(context: Context, packages: List<String>): Boolean {
        val extras = Bundle().apply {
            putStringArrayList(NotificationQueueProvider.ARG_PACKAGES, ArrayList(packages))
        }
        return callProvider(context, NotificationQueueProvider.METHOD_SET_WHITELIST, extras)
            ?.getBoolean(NotificationQueueProvider.RES_OK, false) == true
    }

    fun setAppForeground(context: Context, foreground: Boolean) {
        val extras = Bundle().apply {
            putBoolean(NotificationQueueProvider.ARG_FOREGROUND, foreground)
        }
        callProvider(context, NotificationQueueProvider.METHOD_SET_FOREGROUND, extras)
    }

    fun peekPending(context: Context): List<Map<String, Any>> {
        val rawJson = callProvider(context, NotificationQueueProvider.METHOD_PEEK_PENDING)
            ?.getString(NotificationQueueProvider.RES_ITEMS_JSON) ?: return emptyList()
        return try {
            val array = JSONArray(rawJson)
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
        } catch (e: JSONException) {
            logWarnDebug(context, "Malformed pending JSON from listener provider", e)
            emptyList()
        }
    }

    fun ackPending(context: Context, queueIds: List<String>): Boolean {
        val extras = Bundle().apply {
            putStringArrayList(NotificationQueueProvider.ARG_IDS, ArrayList(queueIds))
        }
        return callProvider(context, NotificationQueueProvider.METHOD_ACK_PENDING, extras)
            ?.getBoolean(NotificationQueueProvider.RES_OK, false) == true
    }

    fun getDiagnostics(context: Context): Pair<Boolean, Int> {
        val bundle = callProvider(context, NotificationQueueProvider.METHOD_GET_DIAGNOSTICS)
            ?: return false to 0
        val connected = bundle.getBoolean(NotificationQueueProvider.RES_LISTENER_CONNECTED, false)
        val count = bundle.getInt(NotificationQueueProvider.RES_PENDING_COUNT, 0)
        return connected to count
    }
}
