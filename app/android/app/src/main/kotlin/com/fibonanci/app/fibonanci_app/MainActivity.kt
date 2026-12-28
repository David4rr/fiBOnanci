package com.fibonanci.app.fibonanci_app

import android.app.DownloadManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import java.util.concurrent.Executors
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.util.Log
import android.view.WindowManager
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.FileProvider
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    companion object {
        private const val TAG = "MainActivity"
        private val ALLOWED_UPDATE_HOSTS = setOf(
            "github.com",
            "objects.githubusercontent.com",
            "release-assets.githubusercontent.com"
        )
        private val ALLOWED_EXTERNAL_SCHEMES = setOf("https", "http", "mailto", "whatsapp")
        private val SAFE_APK_NAME_REGEX = Regex("^[A-Za-z0-9._-]+\\.apk$")
        private val SHA256_REGEX = Regex("^[0-9a-fA-F]{64}$")
    }

    private val METHOD_CHANNEL = "com.fibonanci.app/notification_service"
    private val EVENT_CHANNEL = "com.fibonanci.app/live_notifications"
    private val SMART_INPUT_CHANNEL = "com.fibonanci.app/smart_input"
    private lateinit var smartInputHelper: SmartInputHelper
    private var pendingAuthCallback: ((Boolean) -> Unit)? = null
    private val ipcExecutor = Executors.newSingleThreadExecutor()
    @Volatile
    private var liveEventSink: EventChannel.EventSink? = null
    private var isLiveReceiverRegistered = false
    private val liveNotificationReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != FibonanciNotificationListener.ACTION_NEW_NOTIFICATION) return
            val sink = liveEventSink ?: return
            ipcExecutor.execute {
                val items = NotificationQueueClient.peekPending(applicationContext)
                if (items.isEmpty()) return@execute
                runOnUiThread {
                    if (liveEventSink !== sink) return@runOnUiThread
                    for (item in items) {
                        try {
                            sink.success(item)
                        } catch (e: Exception) {
                            Log.w(TAG, "Live notification emit failed: ${e.javaClass.simpleName}")
                        }
                    }
                }
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableTransparentSystemBars()
    }

    private fun enableTransparentSystemBars() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT < 35) {
            @Suppress("DEPRECATION")
            window.statusBarColor = Color.TRANSPARENT
            @Suppress("DEPRECATION")
            window.navigationBarColor = Color.TRANSPARENT
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && Build.VERSION.SDK_INT < 35) {
            val lp = window.attributes
            lp.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            window.attributes = lp
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        applyHighRefreshRate(true)
        SecurityVaultHelper.applyPrivacyScreen(
            this,
            SecurityVaultHelper.isPrivacyScreenEnabled(applicationContext)
        )
        ensureNotificationListenerBound()
        ipcExecutor.execute { NotificationQueueClient.migrateLegacyPrefsIfNeeded(applicationContext) }
        smartInputHelper = SmartInputHelper(this)
        Thread { cleanupStaleApks(removeInstalledOrOlder = true) }.start()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getDatabaseEncryptionKey" -> {
                    try {
                        result.success(SecurityVaultHelper.getOrCreateDatabaseKey(applicationContext))
                    } catch (e: Exception) {
                        result.error("VAULT_ERROR", e.javaClass.simpleName, null)
                    }
                }
                "encryptSecret" -> {
                    val text = call.argument<String>("text")
                    if (text.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "text is required", null)
                    } else {
                        try {
                            result.success(SecurityVaultHelper.encryptString(text))
                        } catch (e: Exception) {
                            result.error("VAULT_ERROR", e.javaClass.simpleName, null)
                        }
                    }
                }
                "decryptSecret" -> {
                    val payload = call.argument<String>("payload")
                    if (payload.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "payload is required", null)
                    } else {
                        try {
                            result.success(SecurityVaultHelper.decryptString(payload))
                        } catch (e: Exception) {
                            result.error("VAULT_ERROR", e.javaClass.simpleName, null)
                        }
                    }
                }
                "getAppVersion" -> {
                    result.success(readInstalledVersionName())
                }
                "getSecuritySettings" -> {
                    result.success(
                        mapOf(
                            "biometricLockEnabled" to SecurityVaultHelper.isBiometricLockEnabled(applicationContext),
                            "privacyScreenEnabled" to SecurityVaultHelper.isPrivacyScreenEnabled(applicationContext),
                            "isDeviceSecure" to SecurityVaultHelper.isDeviceSecure(applicationContext)
                        )
                    )
                }
                "setBiometricLockEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    result.success(SecurityVaultHelper.setBiometricLockEnabled(applicationContext, enabled))
                }
                "setPrivacyScreenEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    result.success(SecurityVaultHelper.applyPrivacyScreen(this, enabled))
                }
                "authenticateBiometric" -> {
                    val reason = call.argument<String>("reason") ?: "Gunakan sidik jari atau PIN untuk membuka fiBOnanci"
                    SecurityVaultHelper.authenticateUser(
                        this,
                        reason,
                        onResult = { ok -> runOnUiThread { result.success(ok) } },
                        registerPendingResult = { cb -> pendingAuthCallback = cb }
                    )
                }
                "setHighRefreshRate" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    applyHighRefreshRate(enabled)
                    result.success(true)
                }
                "isPermissionGranted" -> {
                    val enabledPackages = NotificationManagerCompat.getEnabledListenerPackages(applicationContext)
                    val isGranted = enabledPackages.contains(applicationContext.packageName)
                    result.success(isGranted)
                }
                "openPermissionSettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.fromParts("package", packageName, null)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e2: Exception) {
                            result.success(false)
                        }
                    }
                }
                "downloadApk" -> {
                    val url = call.argument<String>("url")
                    val safeName = sanitizeApkFileName(call.argument<String>("fileName"))
                    if (url != null && isTrustedUpdateUrl(url) && safeName != null) {
                        result.success(downloadApkViaDownloadManager(url, safeName))
                    } else {
                        Log.w(TAG, "Rejected untrusted APK download request")
                        result.success(-1L)
                    }
                }
                "getDownloadProgress" -> {
                    val downloadId = call.argument<Number>("downloadId")?.toLong()
                    if (downloadId != null && downloadId > 0) {
                        result.success(getDownloadProgress(downloadId))
                    } else {
                        result.success(null)
                    }
                }
                "installApk" -> {
                    val downloadId = call.argument<Number>("downloadId")?.toLong()
                    val expectedSha256 = call.argument<String>("expectedSha256")
                    if (downloadId != null && downloadId > 0) {
                        result.success(installDownloadedApk(downloadId, expectedSha256))
                    } else {
                        result.success(false)
                    }
                }
                "getDeviceAbi" -> {
                    val abi = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"
                    result.success(abi)
                }
                "sendReportEmail" -> {
                    val toEmail = call.argument<String>("toEmail") ?: ""
                    val subject = call.argument<String>("subject") ?: "Laporan Keuangan fiBOnanci"
                    val body = call.argument<String>("body") ?: ""
                    val filePath = call.argument<String>("filePath")
                    if (!filePath.isNullOrBlank()) {
                        Log.w(TAG, "Rejected unsupported file attachment in sendReportEmail")
                        result.error("UNSUPPORTED_ATTACHMENT", "File attachments are disabled", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val mailIntent = Intent(Intent.ACTION_SENDTO).apply {
                            data = Uri.parse("mailto:${Uri.encode(toEmail)}")
                            if (toEmail.isNotBlank()) putExtra(Intent.EXTRA_EMAIL, arrayOf(toEmail))
                            putExtra(Intent.EXTRA_SUBJECT, subject)
                            putExtra(Intent.EXTRA_TEXT, body)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        if (mailIntent.resolveActivity(packageManager) != null) {
                            startActivity(mailIntent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    } catch (e: Exception) {
                        Log.w(TAG, "sendReportEmail failed: ${e.javaClass.simpleName}")
                        result.success(false)
                    }
                }
                "openUrl" -> {
                    val url = call.argument<String>("url")?.trim()
                    val parsed = if (!url.isNullOrEmpty()) Uri.parse(url) else null
                    val scheme = parsed?.scheme?.lowercase()
                    if (url != null && parsed != null && scheme in ALLOWED_EXTERNAL_SCHEMES) {
                        if (isApkUrl(url)) {
                            if (!isTrustedUpdateUrl(url)) {
                                Log.w(TAG, "Rejected untrusted APK openUrl request")
                                result.success(false)
                                return@setMethodCallHandler
                            }
                            val rawName = url.substringAfterLast("/").substringBefore("?")
                            val safeName = sanitizeApkFileName(rawName) ?: "fiBOnanci-update.apk"
                            if (downloadApkViaDownloadManager(url, safeName) > 0) {
                                result.success(true)
                                return@setMethodCallHandler
                            }
                        }
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, parsed)
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            Log.w(TAG, "openUrl failed: ${e.javaClass.simpleName}")
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                "peekPendingNotifications" -> {
                    ipcExecutor.execute {
                        val pending = NotificationQueueClient.peekPending(applicationContext)
                        runOnUiThread { result.success(pending) }
                    }
                }
                "ackPendingNotifications" -> {
                    val rawIds = call.argument<List<*>>("ids")
                    if (rawIds == null) {
                        result.error("INVALID_ARGS", "ids list is required", null)
                    } else {
                        val ids = rawIds.filterIsInstance<String>().filter { it.isNotEmpty() }.distinct()
                        ipcExecutor.execute {
                            val ok = NotificationQueueClient.ackPending(applicationContext, ids)
                            runOnUiThread { result.success(ok) }
                        }
                    }
                }
                "getListenerDiagnostics" -> {
                    val enabled = NotificationManagerCompat.getEnabledListenerPackages(applicationContext)
                    val granted = enabled.contains(applicationContext.packageName)
                    val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                    val batteryIgnored = pm?.isIgnoringBatteryOptimizations(packageName) ?: false
                    ipcExecutor.execute {
                        val (connected, count) = NotificationQueueClient.getDiagnostics(applicationContext)
                        runOnUiThread {
                            result.success(
                                mapOf(
                                    "permissionGranted" to granted,
                                    "listenerConnected" to connected,
                                    "batteryOptimizationIgnored" to batteryIgnored,
                                    "pendingQueueCount" to count
                                )
                            )
                        }
                    }
                }
                "requestRebindListener" -> {
                    result.success(ensureNotificationListenerBound())
                }
                "openBatteryOptimizationSettings" -> {
                    val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    if (intent.resolveActivity(packageManager) != null) {
                        startActivity(intent)
                        result.success(true)
                    } else {
                        result.success(false)
                    }
                }
                "updateAllowedPackages" -> {
                    val packages = call.argument<List<String>>("packages") ?: emptyList()
                    ipcExecutor.execute {
                        val ok = NotificationQueueClient.setDynamicWhitelist(applicationContext, packages)
                        runOnUiThread { result.success(ok) }
                    }
                }
                "getInstalledBankApps" -> {
                    val pm = packageManager
                    Thread {
                        try {
                            val installed = pm.getInstalledApplications(0)
                            val bankApps = ArrayList<Map<String, String>>(installed.size)
                            for (app in installed) {
                                val pkg = app.packageName
                                val label = pm.getApplicationLabel(app).toString()
                                bankApps.add(mapOf("packageName" to pkg, "appName" to label))
                            }
                            bankApps.sortBy { it["appName"]?.lowercase() ?: "" }
                            runOnUiThread { result.success(bankApps) }
                        } catch (_: Exception) {
                            runOnUiThread { result.success(emptyList<Map<String, String>>()) }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }

        // 2. EventChannel for Live Real-Time Notifications (cross-process broadcast -> queue peek)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    liveEventSink = events
                    registerLiveReceiverIfNeeded()
                }

                override fun onCancel(arguments: Any?) {
                    liveEventSink = null
                    unregisterLiveReceiverIfNeeded()
                }
            }
        )

        // 3. MethodChannel for On-Device Voice & Photo OCR Smart Input
        val smartChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMART_INPUT_CHANNEL)
        smartInputHelper.attachChannel(smartChannel)
        smartChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startListening" -> {
                    val locale = call.argument<String>("locale")
                    if (locale.isNullOrBlank()) {
                        result.error("INVALID_LOCALE", "Locale is required", null)
                    } else {
                        smartInputHelper.startHeadlessListening(locale, result)
                    }
                }
                "stopListening" -> {
                    smartInputHelper.stopHeadlessListening(result)
                }
                "cancelListening" -> {
                    smartInputHelper.cancelHeadlessListening(result)
                }
                "recognizeImageText" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Image path is required", null)
                    } else {
                        smartInputHelper.recognizeImageText(path, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun readInstalledVersionName(): String? {
        return try {
            val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
            } else {
                @Suppress("DEPRECATION")
                packageManager.getPackageInfo(packageName, 0)
            }
            info.versionName?.trim()?.ifEmpty { null }
        } catch (e: Exception) {
            Log.w(TAG, "readInstalledVersionName failed: ${e.javaClass.simpleName}")
            null
        }
    }

    private fun isTrustedUpdateUrl(url: String): Boolean {
        val uri = runCatching { Uri.parse(url.trim()) }.getOrNull() ?: return false
        val host = uri.host?.lowercase() ?: return false
        return uri.scheme?.lowercase() == "https" &&
            uri.userInfo.isNullOrEmpty() &&
            host in ALLOWED_UPDATE_HOSTS
    }

    private fun sanitizeApkFileName(raw: String?): String? {
        val base = raw?.trim()?.ifEmpty { "fiBOnanci-update.apk" } ?: "fiBOnanci-update.apk"
        if (base.contains('/') || base.contains('\\') || base.contains("..")) return null
        return if (SAFE_APK_NAME_REGEX.matches(base)) base else null
    }

    private fun verifyUriSha256(uri: Uri, expectedHex: String): Boolean {
        if (!SHA256_REGEX.matches(expectedHex)) return false
        val digest = MessageDigest.getInstance("SHA-256")
        val input = contentResolver.openInputStream(uri) ?: return false
        input.use { stream ->
            val buf = ByteArray(16 * 1024)
            while (true) {
                val read = stream.read(buf)
                if (read <= 0) break
                digest.update(buf, 0, read)
            }
        }
        val actualHex = digest.digest().joinToString("") { "%02x".format(it) }
        return MessageDigest.isEqual(
            actualHex.toByteArray(Charsets.US_ASCII),
            expectedHex.lowercase().toByteArray(Charsets.US_ASCII)
        )
    }

    private fun isApkUrl(url: String): Boolean {
        val clean = url.substringBefore("?").lowercase()
        return clean.endsWith(".apk")
    }

    private fun getInstalledVersionCode(): Long {
        return try {
            val info = packageManager.getPackageInfo(packageName, 0)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode
            else @Suppress("DEPRECATION") info.versionCode.toLong()
        } catch (e: Exception) {
            Log.w(TAG, "getInstalledVersionCode failed: ${e.javaClass.simpleName}")
            -1L
        }
    }

    private fun isAppUpdateApkName(name: String): Boolean {
        return name.startsWith("fiBOnanci", ignoreCase = true) && name.endsWith(".apk", ignoreCase = true)
    }

    private fun isInstalledOrOlderApk(file: java.io.File, installedVersionCode: Long): Boolean {
        if (installedVersionCode <= 0L) return false
        if (!file.exists() || file.length() <= 0L) return true
        val archiveInfo = packageManager.getPackageArchiveInfo(file.absolutePath, 0) ?: return true
        val archiveVersionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            archiveInfo.longVersionCode
        } else {
            @Suppress("DEPRECATION") archiveInfo.versionCode.toLong()
        }
        return archiveVersionCode <= installedVersionCode
    }

    private fun cleanupStaleApks(keepDownloadId: Long? = null, removeInstalledOrOlder: Boolean = false) {
        try {
            val downloadManager = getSystemService(Context.DOWNLOAD_SERVICE) as? DownloadManager
            val keptPaths = mutableSetOf<String>()
            val idsToRemove = mutableListOf<Long>()
            val installedVersionCode = if (removeInstalledOrOlder) getInstalledVersionCode() else -1L

            if (downloadManager != null) {
                downloadManager.query(DownloadManager.Query())?.use { cursor ->
                    val idIdx = cursor.getColumnIndex(DownloadManager.COLUMN_ID)
                    val statusIdx = cursor.getColumnIndex(DownloadManager.COLUMN_STATUS)
                    val uriIdx = cursor.getColumnIndex(DownloadManager.COLUMN_URI)
                    val localUriIdx = cursor.getColumnIndex(DownloadManager.COLUMN_LOCAL_URI)
                    while (cursor.moveToNext()) {
                        if (idIdx == -1) continue
                        val id = cursor.getLong(idIdx)
                        val remoteUri = if (uriIdx != -1) cursor.getString(uriIdx) else null
                        val localUri = if (localUriIdx != -1) cursor.getString(localUriIdx) else null
                        val localFile = localUri?.let { raw -> Uri.parse(raw).path }?.let { java.io.File(it) }
                        val isOurApk = (remoteUri != null && isTrustedUpdateUrl(remoteUri) && isApkUrl(remoteUri)) ||
                            (localFile != null && isAppUpdateApkName(localFile.name))
                        if (!isOurApk) continue

                        if (keepDownloadId != null && id == keepDownloadId) {
                            localFile?.let { keptPaths.add(it.canonicalPath) }
                            continue
                        }
                        val status = if (statusIdx != -1) cursor.getInt(statusIdx) else -1
                        val isActive = status == DownloadManager.STATUS_PENDING ||
                            status == DownloadManager.STATUS_RUNNING ||
                            status == DownloadManager.STATUS_PAUSED
                        if (removeInstalledOrOlder) {
                            if (isActive) {
                                localFile?.let { keptPaths.add(it.canonicalPath) }
                                continue
                            }
                            if (status == DownloadManager.STATUS_SUCCESSFUL &&
                                localFile != null &&
                                !isInstalledOrOlderApk(localFile, installedVersionCode)
                            ) {
                                keptPaths.add(localFile.canonicalPath)
                                continue
                            }
                        }
                        idsToRemove.add(id)
                    }
                }
                if (idsToRemove.isNotEmpty()) {
                    downloadManager.remove(*idsToRemove.toLongArray())
                }
            }

            val privateDir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS)
            privateDir?.listFiles { file -> isAppUpdateApkName(file.name) }?.forEach { file ->
                if (!keptPaths.contains(file.canonicalPath)) {
                    if (!removeInstalledOrOlder || isInstalledOrOlderApk(file, installedVersionCode)) {
                        file.delete()
                    }
                }
            }

            val publicDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            publicDir?.listFiles { file -> isAppUpdateApkName(file.name) }?.forEach { file ->
                if (!keptPaths.contains(file.canonicalPath) &&
                    (!removeInstalledOrOlder || isInstalledOrOlderApk(file, installedVersionCode))
                ) {
                    file.delete()
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "cleanupStaleApks failed: ${e.javaClass.simpleName}")
        }
    }

    private fun downloadApkViaDownloadManager(url: String, fileName: String): Long {
        if (!isTrustedUpdateUrl(url)) return -1L
        val safeName = sanitizeApkFileName(fileName) ?: return -1L
        return try {
            val downloadManager = getSystemService(Context.DOWNLOAD_SERVICE) as? DownloadManager ?: return -1L
            var reusableId = -1L
            downloadManager.query(DownloadManager.Query())?.use { cursor ->
                val idIdx = cursor.getColumnIndex(DownloadManager.COLUMN_ID)
                val uriIdx = cursor.getColumnIndex(DownloadManager.COLUMN_URI)
                val statusIdx = cursor.getColumnIndex(DownloadManager.COLUMN_STATUS)
                val localUriIdx = cursor.getColumnIndex(DownloadManager.COLUMN_LOCAL_URI)
                while (cursor.moveToNext()) {
                    val existingUri = if (uriIdx != -1) cursor.getString(uriIdx) else null
                    if (existingUri != url || idIdx == -1) continue
                    val existingId = cursor.getLong(idIdx)
                    val status = if (statusIdx != -1) cursor.getInt(statusIdx) else -1
                    if (status == DownloadManager.STATUS_PENDING ||
                        status == DownloadManager.STATUS_RUNNING ||
                        status == DownloadManager.STATUS_PAUSED
                    ) {
                        reusableId = existingId
                        break
                    }
                    if (status == DownloadManager.STATUS_SUCCESSFUL) {
                        val localUri = if (localUriIdx != -1) cursor.getString(localUriIdx) else null
                        val file = localUri?.let { raw -> Uri.parse(raw).path }?.let { java.io.File(it) }
                        if (file != null && file.exists() && file.length() > 0L) {
                            reusableId = existingId
                            break
                        }
                    }
                }
            }
            if (reusableId > 0L) {
                cleanupStaleApks(keepDownloadId = reusableId)
                return reusableId
            }

            cleanupStaleApks()
            val uri = Uri.parse(url)
            val request = DownloadManager.Request(uri).apply {
                setTitle("Pembaruan fiBOnanci")
                setDescription("Mengunduh $safeName...")
                setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE)
                setDestinationInExternalFilesDir(applicationContext, Environment.DIRECTORY_DOWNLOADS, safeName)
                setMimeType("application/vnd.android.package-archive")
                setAllowedOverMetered(true)
                setAllowedOverRoaming(true)
            }
            downloadManager.enqueue(request)
        } catch (e: Exception) {
            Log.w(TAG, "downloadApkViaDownloadManager failed: ${e.javaClass.simpleName}")
            -1L
        }
    }

    private fun getDownloadProgress(downloadId: Long): Map<String, Any?>? {
        val downloadManager = getSystemService(Context.DOWNLOAD_SERVICE) as? DownloadManager ?: return null
        val query = DownloadManager.Query().setFilterById(downloadId)
        val cursor = downloadManager.query(query) ?: return null
        return cursor.use {
            if (it.moveToFirst()) {
                val bytesDownloadedIndex = it.getColumnIndex(DownloadManager.COLUMN_BYTES_DOWNLOADED_SO_FAR)
                val totalBytesIndex = it.getColumnIndex(DownloadManager.COLUMN_TOTAL_SIZE_BYTES)
                val statusIndex = it.getColumnIndex(DownloadManager.COLUMN_STATUS)

                val bytesDownloaded = if (bytesDownloadedIndex != -1) it.getLong(bytesDownloadedIndex) else 0L
                val totalBytes = if (totalBytesIndex != -1) it.getLong(totalBytesIndex) else -1L
                val status = if (statusIndex != -1) it.getInt(statusIndex) else -1

                val statusStr = when (status) {
                    DownloadManager.STATUS_PENDING -> "pending"
                    DownloadManager.STATUS_RUNNING -> "running"
                    DownloadManager.STATUS_PAUSED -> "paused"
                    DownloadManager.STATUS_SUCCESSFUL -> "successful"
                    DownloadManager.STATUS_FAILED -> "failed"
                    else -> "unknown"
                }

                val progress = if (totalBytes > 0) {
                    (bytesDownloaded.toDouble() / totalBytes.toDouble()).coerceIn(0.0, 1.0)
                } else {
                    0.0
                }

                mapOf(
                    "status" to statusStr,
                    "bytesDownloaded" to bytesDownloaded,
                    "totalBytes" to totalBytes,
                    "progress" to progress
                )
            } else {
                null
            }
        }
    }

    private fun installDownloadedApk(downloadId: Long, expectedSha256: String? = null): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
                val permIntent = Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                    data = Uri.parse("package:$packageName")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(permIntent)
                return false
            }
            val downloadManager = getSystemService(Context.DOWNLOAD_SERVICE) as? DownloadManager ?: return false
            val uri = downloadManager.getUriForDownloadedFile(downloadId)
                ?: resolveDownloadLocalFileUri(downloadManager, downloadId)
                ?: return false
            if (expectedSha256 != null && !verifyUriSha256(uri, expectedSha256.trim())) {
                Log.w(TAG, "APK SHA-256 verification failed; aborting install")
                downloadManager.remove(downloadId)
                return false
            }
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (e: Exception) {
            Log.w(TAG, "installDownloadedApk failed: ${e.javaClass.simpleName}")
            false
        }
    }

    private fun resolveDownloadLocalFileUri(downloadManager: DownloadManager, downloadId: Long): Uri? {
        val cursor = downloadManager.query(DownloadManager.Query().setFilterById(downloadId)) ?: return null
        return cursor.use {
            if (!it.moveToFirst()) return null
            val idx = it.getColumnIndex(DownloadManager.COLUMN_LOCAL_URI)
            val localUri = if (idx != -1) it.getString(idx) else null
            val path = localUri?.let { raw -> Uri.parse(raw).path } ?: return null
            val file = java.io.File(path)
            if (!file.exists()) return null
            FileProvider.getUriForFile(this@MainActivity, "${applicationContext.packageName}.fileprovider", file)
        }
    }

    private fun applyHighRefreshRate(enabled: Boolean) {
        try {
            @Suppress("DEPRECATION")
            val d = windowManager.defaultDisplay ?: return
            val modes = d.supportedModes
            if (modes.isEmpty()) return
            val cur = d.mode
            val sameRes = modes.filter { it.physicalWidth == cur.physicalWidth && it.physicalHeight == cur.physicalHeight }.ifEmpty { modes.toList() }
            val target = if (enabled) sameRes.maxByOrNull { it.refreshRate } else sameRes.minByOrNull { kotlin.math.abs(it.refreshRate - 60f) }
            if (target != null) {
                val params = window.attributes
                params.preferredDisplayModeId = target.modeId
                params.preferredRefreshRate = target.refreshRate
                window.attributes = params
            }
        } catch (e: Exception) {
            Log.w(TAG, "Apply high refresh rate failed: ${e.javaClass.simpleName}")
        }
    }
    private fun ensureNotificationListenerBound(): Boolean {
        val enabledPackages = NotificationManagerCompat.getEnabledListenerPackages(applicationContext)
        if (!enabledPackages.contains(applicationContext.packageName)) return false
        return try {
            NotificationListenerService.requestRebind(
                ComponentName(applicationContext, FibonanciNotificationListener::class.java)
            )
            true
        } catch (_: SecurityException) {
            false
        } catch (_: IllegalStateException) {
            false
        }
    }

    private fun registerLiveReceiverIfNeeded() {
        if (isLiveReceiverRegistered) return
        val filter = IntentFilter(FibonanciNotificationListener.ACTION_NEW_NOTIFICATION)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(liveNotificationReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                registerReceiver(liveNotificationReceiver, filter)
            }
            isLiveReceiverRegistered = true
        } catch (e: RuntimeException) {
            Log.w(TAG, "registerLiveReceiver failed: ${e.javaClass.simpleName}")
        }
    }

    private fun unregisterLiveReceiverIfNeeded() {
        if (!isLiveReceiverRegistered) return
        try {
            unregisterReceiver(liveNotificationReceiver)
        } catch (_: IllegalArgumentException) {
        } finally {
            isLiveReceiverRegistered = false
        }
    }

    override fun onResume() {
        super.onResume()
        ipcExecutor.execute { NotificationQueueClient.setAppForeground(applicationContext, true) }
        ensureNotificationListenerBound()
    }

    override fun onPause() {
        ipcExecutor.execute { NotificationQueueClient.setAppForeground(applicationContext, false) }
        super.onPause()
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == SecurityVaultHelper.REQUEST_CONFIRM_CREDENTIAL) {
            val cb = pendingAuthCallback
            pendingAuthCallback = null
            cb?.invoke(resultCode == RESULT_OK)
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (::smartInputHelper.isInitialized &&
            smartInputHelper.onRequestPermissionsResult(requestCode, grantResults)
        ) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onStop() {
        SecurityVaultHelper.cancelActiveAuthentication()
        super.onStop()
    }

    override fun onDestroy() {
        liveEventSink = null
        unregisterLiveReceiverIfNeeded()
        if (!ipcExecutor.isShutdown) {
            ipcExecutor.execute { NotificationQueueClient.setAppForeground(applicationContext, false) }
            ipcExecutor.shutdown()
        }
        if (::smartInputHelper.isInitialized) {
            smartInputHelper.dispose()
        }
        super.onDestroy()
    }
}
