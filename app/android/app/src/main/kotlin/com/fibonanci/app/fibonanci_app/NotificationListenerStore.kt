package com.fibonanci.app.fibonanci_app

import android.content.ContentValues
import android.content.Context
import android.content.pm.ApplicationInfo
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.util.Log
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.security.GeneralSecurityException

/**
 * Single-process encrypted SQLite store owned exclusively by the `:listener` process.
 * Never accessed directly from the UI (`:main`) process; cross-process calls go through
 * [NotificationQueueProvider].
 */
class NotificationListenerStore private constructor(private val appContext: Context) :
    SQLiteOpenHelper(appContext, DB_NAME, null, DB_VERSION) {

    companion object {
        private const val TAG = "FibonanciNLStore"
        private const val DB_NAME = "fibonanci_listener_queue.db"
        private const val DB_VERSION = 1
        private const val TABLE_PENDING = "pending_notifications"
        private const val TABLE_STATE = "listener_state"
        private const val KEY_DYNAMIC_WHITELIST = "dynamic_whitelist"
        private const val KEY_APP_FOREGROUND = "app_foreground"
        private const val MAX_PENDING_SIZE = 200
        private const val MAX_PEEK_BYTES = 512 * 1024

        @Volatile
        private var instance: NotificationListenerStore? = null

        fun get(context: Context): NotificationListenerStore {
            return instance ?: synchronized(this) {
                instance ?: NotificationListenerStore(context.applicationContext).also { instance = it }
            }
        }
    }

    private val lock = Any()

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS $TABLE_PENDING (
                queue_id TEXT PRIMARY KEY,
                payload_enc TEXT NOT NULL,
                created_at INTEGER NOT NULL
            )
            """.trimIndent()
        )
        db.execSQL(
            """
            CREATE TABLE IF NOT EXISTS $TABLE_STATE (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            )
            """.trimIndent()
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        // Schema v1 — no migrations yet.
    }

    private fun logWarnDebug(msg: String, error: Throwable? = null) {
        val isDebug = (appContext.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        if (isDebug) Log.w(TAG, if (error != null) "$msg (${error.javaClass.simpleName})" else msg)
    }

    private fun putStateLocked(db: SQLiteDatabase, key: String, value: String) {
        val cv = ContentValues(2).apply {
            put("key", key)
            put("value", value)
        }
        db.insertWithOnConflict(TABLE_STATE, null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }

    private fun getStateLocked(db: SQLiteDatabase, key: String): String? {
        db.query(
            TABLE_STATE,
            arrayOf("value"),
            "key = ?",
            arrayOf(key),
            null,
            null,
            null,
            "1"
        ).use { cursor ->
            return if (cursor.moveToFirst()) cursor.getString(0) else null
        }
    }

    fun setDynamicWhitelist(packages: List<String>): Boolean = synchronized(lock) {
        val normalized = packages.map { it.trim() }.filter { it.isNotEmpty() }.distinct()
        val encrypted = try {
            SecurityVaultHelper.encryptString(JSONArray(normalized).toString())
        } catch (e: GeneralSecurityException) {
            logWarnDebug("Failed encrypting dynamic whitelist", e)
            return false
        }
        putStateLocked(writableDatabase, KEY_DYNAMIC_WHITELIST, encrypted)
        true
    }

    fun hasDynamicWhitelist(): Boolean = synchronized(lock) {
        getStateLocked(readableDatabase, KEY_DYNAMIC_WHITELIST) != null
    }

    /** Returns explicit synced whitelist, or canonical [FibonanciNotificationListener.WHITELIST] before first sync. */
    fun getEffectiveWhitelist(): Set<String> = synchronized(lock) {
        val db = writableDatabase
        val raw = getStateLocked(db, KEY_DYNAMIC_WHITELIST) ?: return FibonanciNotificationListener.WHITELIST
        return try {
            val jsonArray = JSONArray(SecurityVaultHelper.decryptString(raw))
            buildSet {
                for (i in 0 until jsonArray.length()) {
                    val pkg = jsonArray.optString(i).trim()
                    if (pkg.isNotEmpty()) add(pkg)
                }
            }
        } catch (e: GeneralSecurityException) {
            logWarnDebug("Unreadable encrypted dynamic whitelist cleared", e)
            db.delete(TABLE_STATE, "key = ?", arrayOf(KEY_DYNAMIC_WHITELIST))
            emptySet()
        } catch (e: JSONException) {
            logWarnDebug("Corrupted dynamic whitelist cleared", e)
            db.delete(TABLE_STATE, "key = ?", arrayOf(KEY_DYNAMIC_WHITELIST))
            emptySet()
        }
    }

    fun setAppForeground(foreground: Boolean) = synchronized(lock) {
        putStateLocked(writableDatabase, KEY_APP_FOREGROUND, if (foreground) "1" else "0")
    }

    fun isAppForeground(): Boolean = synchronized(lock) {
        getStateLocked(readableDatabase, KEY_APP_FOREGROUND) == "1"
    }

    fun enqueuePending(queueId: String, payload: Map<String, Any>, timestampMs: Long): Boolean = synchronized(lock) {
        val encrypted = try {
            SecurityVaultHelper.encryptString(JSONObject(payload).toString())
        } catch (e: GeneralSecurityException) {
            logWarnDebug("Failed encrypting pending notification", e)
            return false
        }
        val db = writableDatabase
        db.beginTransaction()
        try {
            val cv = ContentValues(3).apply {
                put("queue_id", queueId)
                put("payload_enc", encrypted)
                put("created_at", timestampMs)
            }
            db.insertWithOnConflict(TABLE_PENDING, null, cv, SQLiteDatabase.CONFLICT_IGNORE)
            pruneOverflowLocked(db)
            db.setTransactionSuccessful()
            true
        } finally {
            db.endTransaction()
        }
    }

    private fun pruneOverflowLocked(db: SQLiteDatabase) {
        db.execSQL(
            """
            DELETE FROM $TABLE_PENDING
            WHERE queue_id NOT IN (
                SELECT queue_id FROM $TABLE_PENDING
                ORDER BY created_at DESC, rowid DESC
                LIMIT $MAX_PENDING_SIZE
            )
            """.trimIndent()
        )
    }

    fun peekPendingJson(): String = synchronized(lock) {
        val db = writableDatabase
        val result = JSONArray()
        val corruptIds = mutableListOf<String>()
        var approxBytes = 2
        db.query(
            TABLE_PENDING,
            arrayOf("queue_id", "payload_enc"),
            null,
            null,
            null,
            null,
            "created_at ASC, rowid ASC"
        ).use { cursor ->
            while (cursor.moveToNext()) {
                val qid = cursor.getString(0)
                val rawEnc = cursor.getString(1)
                val obj = try {
                    JSONObject(SecurityVaultHelper.decryptString(rawEnc))
                } catch (e: GeneralSecurityException) {
                    logWarnDebug("Dropping unreadable pending notification row", e)
                    corruptIds.add(qid)
                    continue
                } catch (e: JSONException) {
                    logWarnDebug("Dropping malformed pending notification row", e)
                    corruptIds.add(qid)
                    continue
                }
                val itemBytes = obj.toString().toByteArray(Charsets.UTF_8).size + 1
                if (result.length() > 0 && approxBytes + itemBytes > MAX_PEEK_BYTES) break
                result.put(obj)
                approxBytes += itemBytes
            }
        }
        if (corruptIds.isNotEmpty()) {
            ackPendingLocked(db, corruptIds.toSet())
        }
        result.toString()
    }

    fun ackPending(queueIds: Set<String>) = synchronized(lock) {
        if (queueIds.isEmpty()) return
        ackPendingLocked(writableDatabase, queueIds)
    }

    private fun ackPendingLocked(db: SQLiteDatabase, queueIds: Set<String>) {
        db.beginTransaction()
        try {
            for (id in queueIds) {
                if (id.isNotEmpty()) db.delete(TABLE_PENDING, "queue_id = ?", arrayOf(id))
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    fun pendingCount(): Int = synchronized(lock) {
        readableDatabase.rawQuery("SELECT COUNT(*) FROM $TABLE_PENDING", null).use { cursor ->
            return if (cursor.moveToFirst()) cursor.getInt(0) else 0
        }
    }

    fun migrateLegacy(whitelistPackages: List<String>?, pendingItemsJson: String?): Boolean = synchronized(lock) {
        if (whitelistPackages != null && !hasDynamicWhitelist()) {
            if (!setDynamicWhitelist(whitelistPackages)) return false
        }
        if (!pendingItemsJson.isNullOrBlank()) {
            val array = try {
                JSONArray(pendingItemsJson)
            } catch (e: JSONException) {
                logWarnDebug("Ignoring malformed legacy pending queue", e)
                return false
            }
            val db = writableDatabase
            db.beginTransaction()
            try {
                for (i in 0 until array.length()) {
                    val obj = array.optJSONObject(i) ?: continue
                    val qid = obj.optString("queueId", "").trim()
                    if (qid.isEmpty()) continue
                    val ts = obj.optLong("timestamp", System.currentTimeMillis())
                    val encrypted = try {
                        SecurityVaultHelper.encryptString(obj.toString())
                    } catch (e: GeneralSecurityException) {
                        logWarnDebug("Failed re-encrypting legacy notification item", e)
                        return false
                    }
                    val cv = ContentValues(3).apply {
                        put("queue_id", qid)
                        put("payload_enc", encrypted)
                        put("created_at", ts)
                    }
                    db.insertWithOnConflict(TABLE_PENDING, null, cv, SQLiteDatabase.CONFLICT_IGNORE)
                }
                pruneOverflowLocked(db)
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        }
        true
    }
}
