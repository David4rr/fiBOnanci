package com.fibonanci.app.fibonanci_app

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.net.Uri
import android.os.Bundle

/**
 * Private (`exported="false"`) IPC bridge hosted inside the `:listener` process so the `:main`
 * Flutter process can read/ack queued notifications, push whitelist updates, and inspect real
 * listener connection state without sharing `SharedPreferences` or static memory across processes.
 */
class NotificationQueueProvider : ContentProvider() {

    companion object {
        const val METHOD_SET_WHITELIST = "setWhitelist"
        const val METHOD_SET_FOREGROUND = "setAppForeground"
        const val METHOD_PEEK_PENDING = "peekPending"
        const val METHOD_ACK_PENDING = "ackPending"
        const val METHOD_GET_DIAGNOSTICS = "getDiagnostics"
        const val METHOD_MIGRATE_LEGACY = "migrateLegacy"

        const val ARG_PACKAGES = "packages"
        const val ARG_FOREGROUND = "foreground"
        const val ARG_IDS = "ids"
        const val ARG_HAS_WHITELIST = "hasWhitelist"
        const val ARG_PENDING_JSON = "pendingJson"

        const val RES_OK = "ok"
        const val RES_ITEMS_JSON = "itemsJson"
        const val RES_LISTENER_CONNECTED = "listenerConnected"
        const val RES_PENDING_COUNT = "pendingCount"

        fun uri(packageName: String): Uri = Uri.parse("content://$packageName.notification_queue")
    }

    override fun onCreate(): Boolean = true

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle? {
        val ctx = context?.applicationContext ?: return null
        val store = NotificationListenerStore.get(ctx)
        return when (method) {
            METHOD_SET_WHITELIST -> {
                val pkgs = extras?.getStringArrayList(ARG_PACKAGES) ?: emptyList()
                Bundle().apply { putBoolean(RES_OK, store.setDynamicWhitelist(pkgs)) }
            }
            METHOD_SET_FOREGROUND -> {
                val foreground = extras?.getBoolean(ARG_FOREGROUND, false) ?: false
                store.setAppForeground(foreground)
                Bundle().apply { putBoolean(RES_OK, true) }
            }
            METHOD_PEEK_PENDING -> Bundle().apply {
                putString(RES_ITEMS_JSON, store.peekPendingJson())
            }
            METHOD_ACK_PENDING -> {
                val ids = extras?.getStringArrayList(ARG_IDS)?.filter { it.isNotEmpty() }?.toSet() ?: emptySet()
                store.ackPending(ids)
                Bundle().apply { putBoolean(RES_OK, true) }
            }
            METHOD_GET_DIAGNOSTICS -> Bundle().apply {
                putBoolean(RES_LISTENER_CONNECTED, FibonanciNotificationListener.isListenerConnected)
                putInt(RES_PENDING_COUNT, store.pendingCount())
            }
            METHOD_MIGRATE_LEGACY -> {
                val hasWhitelist = extras?.getBoolean(ARG_HAS_WHITELIST, false) ?: false
                val pkgs = if (hasWhitelist) extras?.getStringArrayList(ARG_PACKAGES) ?: emptyList() else null
                val pendingJson = extras?.getString(ARG_PENDING_JSON)
                Bundle().apply { putBoolean(RES_OK, store.migrateLegacy(pkgs, pendingJson)) }
            }
            else -> null
        }
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?
    ): Cursor? = null

    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int = 0
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int = 0
}
