import Foundation
import Security

/// Stores JWT tokens securely in the iOS Keychain.
/// Mirrors Android's TokenManager.kt (Jetpack DataStore → Keychain).
final class KeychainTokenManager {

    static let shared = KeychainTokenManager()
    private init() {}

    // MARK: - Keys
    private enum Key {
        static let accessToken   = "asfalis_access_token"
        static let refreshToken  = "asfalis_refresh_token"
        static let sosToken      = "asfalis_sos_token"
        static let expiresAt     = "asfalis_expires_at"   // stored as ISO-8601 string
    }

    // MARK: - Public API

    var accessToken: String? {
        get { read(key: Key.accessToken) }
        set { newValue == nil ? delete(key: Key.accessToken) : save(key: Key.accessToken, value: newValue!) }
    }

    var refreshToken: String? {
        get { read(key: Key.refreshToken) }
        set { newValue == nil ? delete(key: Key.refreshToken) : save(key: Key.refreshToken, value: newValue!) }
    }

    var sosToken: String? {
        get { read(key: Key.sosToken) }
        set { newValue == nil ? delete(key: Key.sosToken) : save(key: Key.sosToken, value: newValue!) }
    }

    /// Seconds from now until access_token expires
    var expiresIn: Int? {
        get {
            guard let s = read(key: Key.expiresAt),
                  let d = ISO8601DateFormatter().date(from: s) else { return nil }
            return max(0, Int(d.timeIntervalSinceNow))
        }
        set {
            if let seconds = newValue {
                let date = Date().addingTimeInterval(TimeInterval(seconds))
                save(key: Key.expiresAt, value: ISO8601DateFormatter().string(from: date))
            } else {
                delete(key: Key.expiresAt)
            }
        }
    }

    func storeAuthData(accessToken: String,
                       refreshToken: String,
                       sosToken: String?,
                       expiresIn: Int?) {
        self.accessToken  = accessToken
        self.refreshToken = refreshToken
        self.sosToken     = sosToken
        self.expiresIn    = expiresIn
    }

    func clearAll() {
        delete(key: Key.accessToken)
        delete(key: Key.refreshToken)
        delete(key: Key.sosToken)
        delete(key: Key.expiresAt)
    }

    var isLoggedIn: Bool { accessToken != nil }

    /// True when the access token expires in < 60 s (same proactive threshold as Android)
    var isNearExpiry: Bool {
        guard let seconds = expiresIn else { return false }
        return seconds < 60
    }

    // MARK: - Keychain Internals

    private func save(key: String, value: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String:       kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecValueData as String:   data
        ]
        SecItemDelete(query as CFDictionary)
        SecItemAdd(query as CFDictionary, nil)
    }

    private func read(key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String:       kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecReturnData as String:  true,
            kSecMatchLimit as String:  kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func delete(key: String) {
        let query: [String: Any] = [
            kSecClass as String:       kSecClassGenericPassword,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}
