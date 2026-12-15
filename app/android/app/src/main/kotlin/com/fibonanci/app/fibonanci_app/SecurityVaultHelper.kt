package com.fibonanci.app.fibonanci_app

import android.app.Activity
import android.app.KeyguardManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.view.WindowManager
import java.io.IOException
import java.security.GeneralSecurityException
import java.security.KeyStore
import java.security.KeyStoreException
import java.security.SecureRandom
import java.util.concurrent.atomic.AtomicBoolean
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

object SecurityVaultHelper {
    private const val ANDROID_KEYSTORE = "AndroidKeyStore"
    private const val MASTER_KEY_ALIAS = "fibonanci_master_key_v1"
    private const val TRANSFORMATION = "AES/GCM/NoPadding"
    private const val GCM_IV_BYTES = 12
    private const val GCM_TAG_BITS = 128
    private const val CIPHER_PREFIX = "ENC_V1:"

    private const val VAULT_PREFS = "fibonanci_security_vault"
    private const val KEY_DB_SECRET = "encrypted_db_key_v1"
    private const val KEY_BIOMETRIC_ENABLED = "biometric_lock_enabled"
    private const val KEY_PRIVACY_SCREEN = "privacy_screen_enabled"
    private val HEX_KEY_REGEX = Regex("^[0-9a-fA-F]{64}$")

    const val REQUEST_CONFIRM_CREDENTIAL = 9412

    @Volatile
    private var activeCancellationSignal: CancellationSignal? = null

    /**
     * Note: [setUserAuthenticationRequired] is intentionally omitted on this shared alias because
     * [FibonanciNotificationListener] must encrypt queued banking receipts while the device is locked.
     */
    @Synchronized
    private fun getOrCreateMasterKey(): SecretKey {
        val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        if (keyStore.containsAlias(MASTER_KEY_ALIAS)) {
            val entry = keyStore.getEntry(MASTER_KEY_ALIAS, null)
            if (entry is KeyStore.SecretKeyEntry) return entry.secretKey
            throw KeyStoreException("Unexpected KeyStore entry type for $MASTER_KEY_ALIAS")
        }
        val keyGenerator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        val spec = KeyGenParameterSpec.Builder(
            MASTER_KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .setRandomizedEncryptionRequired(true)
            .build()
        keyGenerator.init(spec)
        return keyGenerator.generateKey()
    }

    @Throws(GeneralSecurityException::class)
    fun encryptString(plainText: String): String {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateMasterKey())
        val ivBytes = cipher.iv
        if (ivBytes == null || ivBytes.size != GCM_IV_BYTES) {
            throw GeneralSecurityException("Unexpected GCM IV length")
        }
        val iv = Base64.encodeToString(ivBytes, Base64.NO_WRAP)
        val encrypted = Base64.encodeToString(
            cipher.doFinal(plainText.toByteArray(Charsets.UTF_8)),
            Base64.NO_WRAP
        )
        return "$CIPHER_PREFIX$iv:$encrypted"
    }

    @Throws(GeneralSecurityException::class)
    fun decryptString(raw: String): String {
        if (!raw.startsWith(CIPHER_PREFIX)) {
            throw GeneralSecurityException("Missing expected cipher prefix")
        }
        val payload = raw.removePrefix(CIPHER_PREFIX)
        val sepIdx = payload.indexOf(':')
        if (sepIdx <= 0 || sepIdx >= payload.length - 1) {
            throw GeneralSecurityException("Malformed encrypted payload layout")
        }
        val iv = try {
            Base64.decode(payload.substring(0, sepIdx), Base64.NO_WRAP)
        } catch (e: IllegalArgumentException) {
            throw GeneralSecurityException("Invalid base64 IV", e)
        }
        if (iv.size != GCM_IV_BYTES) {
            throw GeneralSecurityException("Invalid GCM IV length: ${iv.size}")
        }
        val cipherBytes = try {
            Base64.decode(payload.substring(sepIdx + 1), Base64.NO_WRAP)
        } catch (e: IllegalArgumentException) {
            throw GeneralSecurityException("Invalid base64 ciphertext", e)
        }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.DECRYPT_MODE, getOrCreateMasterKey(), GCMParameterSpec(GCM_TAG_BITS, iv))
        return String(cipher.doFinal(cipherBytes), Charsets.UTF_8)
    }

    /**
     * Strictly returns the persisted 256-bit hex database key. Never overwrites an existing entry
     * if decryption fails transiently, preventing irreversible loss of the encrypted database.
     */
    @Synchronized
    @Throws(GeneralSecurityException::class, IOException::class)
    fun getOrCreateDatabaseKey(context: Context): String {
        val prefs = context.getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE)
        if (prefs.contains(KEY_DB_SECRET)) {
            val stored = prefs.getString(KEY_DB_SECRET, null)
            if (stored.isNullOrBlank()) {
                throw GeneralSecurityException("Stored database key record is empty")
            }
            val decrypted = decryptString(stored)
            if (!HEX_KEY_REGEX.matches(decrypted)) {
                throw GeneralSecurityException("Decrypted database key failed format check")
            }
            return decrypted
        }
        val randomBytes = ByteArray(32)
        val hexKey = try {
            SecureRandom().nextBytes(randomBytes)
            randomBytes.joinToString("") { "%02x".format(it) }
        } finally {
            randomBytes.fill(0)
        }
        val encryptedKey = encryptString(hexKey)
        if (!prefs.edit().putString(KEY_DB_SECRET, encryptedKey).commit()) {
            throw IOException("Failed to commit encrypted database key")
        }
        return hexKey
    }

    fun isDeviceSecure(context: Context): Boolean {
        val km = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        return km?.isDeviceSecure == true
    }

    fun isBiometricLockEnabled(context: Context): Boolean {
        val prefs = context.getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE)
        return prefs.getBoolean(KEY_BIOMETRIC_ENABLED, false)
    }

    fun setBiometricLockEnabled(context: Context, enabled: Boolean): Boolean {
        val prefs = context.getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE)
        return prefs.edit().putBoolean(KEY_BIOMETRIC_ENABLED, enabled).commit()
    }

    fun isPrivacyScreenEnabled(context: Context): Boolean {
        val prefs = context.getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE)
        return prefs.getBoolean(KEY_PRIVACY_SCREEN, false)
    }

    fun applyPrivacyScreen(activity: Activity, enabled: Boolean): Boolean {
        val prefs = activity.applicationContext.getSharedPreferences(VAULT_PREFS, Context.MODE_PRIVATE)
        val saved = prefs.edit().putBoolean(KEY_PRIVACY_SCREEN, enabled).commit()
        if (!saved) return false
        activity.runOnUiThread {
            if (activity.isFinishing || activity.isDestroyed) return@runOnUiThread
            if (enabled) {
                activity.window?.setFlags(
                    WindowManager.LayoutParams.FLAG_SECURE,
                    WindowManager.LayoutParams.FLAG_SECURE
                )
            } else {
                activity.window?.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            }
        }
        return true
    }

    fun cancelActiveAuthentication() {
        val signal = activeCancellationSignal
        activeCancellationSignal = null
        signal?.cancel()
    }

    @Suppress("DEPRECATION")
    fun authenticateUser(
        activity: Activity,
        reason: String,
        onResult: (Boolean) -> Unit,
        registerPendingResult: (((Boolean) -> Unit)?) -> Unit
    ) {
        val replied = AtomicBoolean(false)
        fun deliver(ok: Boolean) {
            if (replied.compareAndSet(false, true)) {
                activeCancellationSignal = null
                onResult(ok)
            }
        }

        val km = activity.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        if (km == null || !km.isDeviceSecure) {
            deliver(false)
            return
        }

        cancelActiveAuthentication()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val signal = CancellationSignal()
            activeCancellationSignal = signal
            try {
                val builder = BiometricPrompt.Builder(activity)
                    .setTitle("Verifikasi Keamanan fiBOnanci")
                    .setSubtitle(reason)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    builder.setAllowedAuthenticators(
                        BiometricManager.Authenticators.BIOMETRIC_STRONG or
                            BiometricManager.Authenticators.DEVICE_CREDENTIAL
                    )
                } else {
                    builder.setDeviceCredentialAllowed(true)
                }
                builder.build().authenticate(
                    signal,
                    activity.mainExecutor,
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult?) = deliver(true)
                        override fun onAuthenticationError(errorCode: Int, errString: CharSequence?) = deliver(false)
                        override fun onAuthenticationFailed() {}
                    }
                )
                return
            } catch (_: UnsupportedOperationException) {
                activeCancellationSignal = null
            } catch (_: SecurityException) {
                deliver(false)
                return
            } catch (_: IllegalStateException) {
                deliver(false)
                return
            }
        }

        val intent = km.createConfirmDeviceCredentialIntent("Verifikasi Keamanan fiBOnanci", reason)
        if (intent == null) {
            deliver(false)
            return
        }
        registerPendingResult(::deliver)
        try {
            activity.startActivityForResult(intent, REQUEST_CONFIRM_CREDENTIAL)
        } catch (_: ActivityNotFoundException) {
            registerPendingResult(null)
            deliver(false)
        } catch (_: SecurityException) {
            registerPendingResult(null)
            deliver(false)
        }
    }
}
