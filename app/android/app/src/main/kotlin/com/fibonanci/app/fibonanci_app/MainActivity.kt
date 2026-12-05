package com.fibonanci.app.fibonanci_app

import android.app.ActivityManager
import android.app.DownloadManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.provider.Settings
import android.service.notification.NotificationListenerService
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val METHOD_CHANNEL = "com.fibonanci.app/notification_service"
    private val EVENT_CHANNEL = "com.fibonanci.app/live_notifications"
    private val SMART_INPUT_CHANNEL = "com.fibonanci.app/smart_input"
    private val LOCAL_LLM_CHANNEL = "com.fibonanci.app/local_llm"
    private lateinit var smartInputHelper: SmartInputHelper
    private lateinit var localLlmHelper: LocalLlmHelper
    private var pendingAuthCallback: ((Boolean) -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        applyHighRefreshRate(true)
        SecurityVaultHelper.applyPrivacyScreen(
            this,
            SecurityVaultHelper.isPrivacyScreenEnabled(applicationContext)
        )
        ensureNotificationListenerBound()
        smartInputHelper = SmartInputHelper(this)
        localLlmHelper = LocalLlmHelper(applicationContext)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LOCAL_LLM_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "generateResponse" -> {
                    val modelPath = call.argument<String>("modelPath") ?: ""
                    val prompt = call.argument<String>("prompt") ?: ""
                    localLlmHelper.generateResponse(modelPath, prompt, result)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getDatabaseEncryptionKey" -> {
                    result.success(SecurityVaultHelper.getOrCreateDatabaseKey(applicationContext))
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
                    SecurityVaultHelper.setBiometricLockEnabled(applicationContext, enabled)
                    result.success(true)
                }
                "setPrivacyScreenEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    SecurityVaultHelper.applyPrivacyScreen(this, enabled)
                    result.success(true)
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
                    val fileName = call.argument<String>("fileName") ?: "fiBOnanci-update.apk"
                    if (!url.isNullOrBlank()) {
                        val downloadId = downloadApkViaDownloadManager(url, fileName)
                        result.success(downloadId)
                    } else {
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
                    if (downloadId != null && downloadId > 0) {
                        result.success(installDownloadedApk(downloadId))
                    } else {
                        result.success(false)
                    }
                }
                "getDeviceAbi" -> {
                    val abi = Build.SUPPORTED_ABIS.firstOrNull() ?: "arm64-v8a"
                    result.success(abi)
                }
                "getDeviceSpecs" -> {
                    val abi = Build.SUPPORTED_ABIS.firstOrNull() ?: "unknown"
                    val is64Bit = Build.SUPPORTED_64_BIT_ABIS.isNotEmpty()
                    val am = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                    val memInfo = ActivityManager.MemoryInfo()
                    am.getMemoryInfo(memInfo)
                    val totalRamMb = (memInfo.totalMem / (1024L * 1024L)).toInt()
                    val stat = StatFs(filesDir.absolutePath)
                    val freeStorageMb = (stat.availableBytes / (1024L * 1024L)).toInt()
                    result.success(
                        mapOf(
                            "abi" to abi,
                            "is64Bit" to is64Bit,
                            "totalRamMb" to totalRamMb,
                            "freeStorageMb" to freeStorageMb
                        )
                    )
                }
                "sendReportEmail" -> {
                    val toEmail = call.argument<String>("toEmail") ?: ""
                    val subject = call.argument<String>("subject") ?: "Laporan Keuangan fiBOnanci"
                    val body = call.argument<String>("body") ?: ""
                    val filePath = call.argument<String>("filePath")
                    try {
                        if (filePath.isNullOrBlank()) {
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
                        } else {
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = "message/rfc822"
                                if (toEmail.isNotBlank()) putExtra(Intent.EXTRA_EMAIL, arrayOf(toEmail))
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                                putExtra(Intent.EXTRA_TEXT, body)
                                val f = java.io.File(filePath)
                                if (f.exists()) {
                                    val uri = FileProvider.getUriForFile(
                                        this@MainActivity,
                                        "${applicationContext.packageName}.fileprovider",
                                        f
                                    )
                                    putExtra(Intent.EXTRA_STREAM, uri)
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                }
                            }
                            val chooser = Intent.createChooser(intent, "Kirim via Email").apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(chooser)
                            result.success(true)
                        }
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (!url.isNullOrBlank()) {
                        if (isApkUrl(url)) {
                            val fileName = url.substringAfterLast("/").substringBefore("?").ifBlank { "fiBOnanci-update.apk" }
                            if (downloadApkViaDownloadManager(url, fileName) > 0) {
                                result.success(true)
                                return@setMethodCallHandler
                            }
                        }
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                "getPendingNotifications" -> {
                    val pending = FibonanciNotificationListener.getAndClearPending(applicationContext)
                    result.success(pending)
                }
                "updateAllowedPackages" -> {
                    val packages = call.argument<List<String>>("packages") ?: emptyList()
                    FibonanciNotificationListener.setDynamicWhitelist(applicationContext, packages)
                    result.success(true)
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

        // 2. EventChannel for Live Real-Time Notifications
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    FibonanciNotificationListener.liveNotificationListener = { payload ->
                        runOnUiThread {
                            events?.success(payload)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    FibonanciNotificationListener.liveNotificationListener = null
                }
            }
        )

        // 3. MethodChannel for On-Device Voice & Photo OCR Smart Input
        val smartChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SMART_INPUT_CHANNEL)
        smartInputHelper.attachChannel(smartChannel)
        smartChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startListening" -> {
                    val locale = call.argument<String>("locale") ?: "id-ID"
                    smartInputHelper.startHeadlessListening(locale, result)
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
                        result.success(null)
                    } else {
                        smartInputHelper.recognizeImageText(path, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isApkUrl(url: String): Boolean {
        val clean = url.substringBefore("?").lowercase()
        return clean.endsWith(".apk")
    }

    private fun cleanupStaleApks() {
        try {
            val downloadsDir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
            downloadsDir?.listFiles { file ->
                file.name.startsWith("fiBOnanci", ignoreCase = true) && file.name.endsWith(".apk", ignoreCase = true)
            }?.forEach { it.delete() }
        } catch (_: Exception) {}
    }

    private fun downloadApkViaDownloadManager(url: String, fileName: String): Long {
        return try {
            val downloadManager = getSystemService(Context.DOWNLOAD_SERVICE) as? DownloadManager ?: return -1L
            val activeQuery = DownloadManager.Query().setFilterByStatus(
                DownloadManager.STATUS_PENDING or DownloadManager.STATUS_RUNNING
            )
            downloadManager.query(activeQuery)?.use { cursor ->
                val idIdx = cursor.getColumnIndex(DownloadManager.COLUMN_ID)
                val uriIdx = cursor.getColumnIndex(DownloadManager.COLUMN_URI)
                while (cursor.moveToNext()) {
                    val existingUri = if (uriIdx != -1) cursor.getString(uriIdx) else null
                    if (existingUri == url && idIdx != -1) {
                        return cursor.getLong(idIdx)
                    }
                }
            }
            cleanupStaleApks()
            val uri = Uri.parse(url)
            val request = DownloadManager.Request(uri).apply {
                setTitle("Pembaruan fiBOnanci")
                setDescription("Mengunduh $fileName...")
                setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, fileName)
                setMimeType("application/vnd.android.package-archive")
                setAllowedOverMetered(true)
                setAllowedOverRoaming(true)
            }
            downloadManager.enqueue(request)
        } catch (_: Exception) {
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

    private fun installDownloadedApk(downloadId: Long): Boolean {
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
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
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
        } catch (_: Exception) {}
    }
    private fun ensureNotificationListenerBound() {
        try {
            val enabledPackages = NotificationManagerCompat.getEnabledListenerPackages(applicationContext)
            if (enabledPackages.contains(applicationContext.packageName)) {
                NotificationListenerService.requestRebind(
                    ComponentName(applicationContext, FibonanciNotificationListener::class.java)
                )
            }
        } catch (_: Exception) {}
    }

    override fun onResume() {
        super.onResume()
        FibonanciNotificationListener.isAppForeground = true
        ensureNotificationListenerBound()
    }

    override fun onPause() {
        FibonanciNotificationListener.isAppForeground = false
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

    override fun onDestroy() {
        FibonanciNotificationListener.isAppForeground = false
        FibonanciNotificationListener.liveNotificationListener = null
        if (::smartInputHelper.isInitialized) {
            smartInputHelper.dispose()
        }
        super.onDestroy()
    }
}
