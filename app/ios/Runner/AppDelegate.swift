import CryptoKit
import Flutter
import LocalAuthentication
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let channelName = "com.fibonanci.app/notification_service"
  private var securityChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: Self.channelName,
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      IosSecurityVault.handle(call, result: result)
    }
    securityChannel = channel
  }
}

private enum IosSecurityVault {
  private static let service = "com.fibonanci.app.security_vault"
  private static let dbKeyAccount = "database_encryption_key_v1"
  private static let masterKeyAccount = "aes_gcm_master_key_v1"
  private static let cipherPrefix = "ENC_V1:"
  private static let bioEnabledKey = "fibonanci_biometric_lock_enabled"
  private static let privacyScreenKey = "fibonanci_privacy_screen_enabled"

  static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getDatabaseEncryptionKey":
      do {
        result(try getOrCreateDatabaseKey())
      } catch {
        result(FlutterError(code: "keychain_error", message: error.localizedDescription, details: nil))
      }
    case "encryptSecret":
      guard let args = call.arguments as? [String: Any], let text = args["text"] as? String, !text.isEmpty else {
        result(FlutterError(code: "invalid_args", message: "Secret text is required.", details: nil))
        return
      }
      do {
        result(try encryptString(text))
      } catch {
        result(FlutterError(code: "encrypt_error", message: error.localizedDescription, details: nil))
      }
    case "decryptSecret":
      guard let args = call.arguments as? [String: Any], let payload = args["payload"] as? String, !payload.isEmpty else {
        result(FlutterError(code: "invalid_args", message: "Encrypted payload is required.", details: nil))
        return
      }
      do {
        result(try decryptString(payload))
      } catch {
        result(FlutterError(code: "decrypt_error", message: error.localizedDescription, details: nil))
      }
    case "getSecuritySettings":
      let ctx = LAContext()
      var err: NSError?
      let secure = ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err)
      result([
        "biometricLockEnabled": UserDefaults.standard.bool(forKey: bioEnabledKey),
        "privacyScreenEnabled": UserDefaults.standard.bool(forKey: privacyScreenKey),
        "isDeviceSecure": secure,
      ])
    case "setBiometricLockEnabled":
      let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool ?? false
      UserDefaults.standard.set(enabled, forKey: bioEnabledKey)
      result(true)
    case "setPrivacyScreenEnabled":
      let enabled = (call.arguments as? [String: Any])?["enabled"] as? Bool ?? false
      UserDefaults.standard.set(enabled, forKey: privacyScreenKey)
      result(true)
    case "authenticateBiometric":
      let reason = (call.arguments as? [String: Any])?["reason"] as? String ?? "Verifikasi identitas untuk membuka fiBOnanci"
      let ctx = LAContext()
      var err: NSError?
      guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else {
        result(false)
        return
      }
      ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
        DispatchQueue.main.async { result(ok) }
      }
    case "getAppVersion":
      let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
      result(ver)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func readKeychain(account: String) throws -> Data? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let data = item as? Data else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Keychain read failed (\(status))."])
    }
    return data
  }

  private static func saveKeychain(account: String, data: Data) throws {
    let attrs: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      kSecValueData as String: data,
    ]
    let status = SecItemAdd(attrs as CFDictionary, nil)
    guard status == errSecSuccess else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Keychain write failed (\(status))."])
    }
  }

  private static func randomBytes(_ count: Int) throws -> Data {
    var bytes = [UInt8](repeating: 0, count: count)
    let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
    guard status == errSecSuccess else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(status), userInfo: [NSLocalizedDescriptionKey: "CSPRNG failed (\(status))."])
    }
    return Data(bytes)
  }

  private static func getOrCreateDatabaseKey() throws -> String {
    if let existing = try readKeychain(account: dbKeyAccount) {
      guard let hex = String(data: existing, encoding: .utf8),
            hex.count == 64,
            hex.allSatisfy({ $0.isHexDigit }) else {
        throw NSError(domain: "fibonanci.vault", code: -1, userInfo: [NSLocalizedDescriptionKey: "Stored database key is malformed."])
      }
      return hex
    }
    let bytes = try randomBytes(32)
    let hex = bytes.map { String(format: "%02x", $0) }.joined()
    try saveKeychain(account: dbKeyAccount, data: Data(hex.utf8))
    return hex
  }

  private static func getOrCreateMasterKey() throws -> SymmetricKey {
    if let existing = try readKeychain(account: masterKeyAccount) {
      guard existing.count == 32 else {
        throw NSError(domain: "fibonanci.vault", code: -2, userInfo: [NSLocalizedDescriptionKey: "Stored master key length is invalid."])
      }
      return SymmetricKey(data: existing)
    }
    let bytes = try randomBytes(32)
    try saveKeychain(account: masterKeyAccount, data: bytes)
    return SymmetricKey(data: bytes)
  }

  private static func encryptString(_ plainText: String) throws -> String {
    let key = try getOrCreateMasterKey()
    let sealed = try AES.GCM.seal(Data(plainText.utf8), using: key)
    let iv = Data(sealed.nonce).base64EncodedString()
    let payload = (sealed.ciphertext + sealed.tag).base64EncodedString()
    return "\(cipherPrefix)\(iv):\(payload)"
  }

  private static func decryptString(_ raw: String) throws -> String {
    guard raw.hasPrefix(cipherPrefix) else {
      throw NSError(domain: "fibonanci.vault", code: -3, userInfo: [NSLocalizedDescriptionKey: "Missing cipher prefix."])
    }
    let parts = raw.dropFirst(cipherPrefix.count).split(separator: ":", maxSplits: 1)
    guard parts.count == 2,
          let ivData = Data(base64Encoded: String(parts[0])),
          ivData.count == 12,
          let combined = Data(base64Encoded: String(parts[1])),
          combined.count >= 16 else {
      throw NSError(domain: "fibonanci.vault", code: -4, userInfo: [NSLocalizedDescriptionKey: "Malformed encrypted payload."])
    }
    let ct = combined.prefix(combined.count - 16)
    let tag = combined.suffix(16)
    let box = try AES.GCM.SealedBox(nonce: AES.GCM.Nonce(data: ivData), ciphertext: ct, tag: tag)
    let opened = try AES.GCM.open(box, using: try getOrCreateMasterKey())
    guard let text = String(data: opened, encoding: .utf8) else {
      throw NSError(domain: "fibonanci.vault", code: -5, userInfo: [NSLocalizedDescriptionKey: "Invalid UTF-8 plaintext."])
    }
    return text
  }
}
