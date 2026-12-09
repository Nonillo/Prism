import Foundation
import CryptoKit
import Security

/// Loads (or creates on first run) the 256-bit history key, stored as a generic password
/// in the Keychain: service `dev.local.prism`, accessible after first unlock, this device only.
///
/// The data-protection keychain is tried first (no access prompts at all). Apps without a
/// keychain-access-group entitlement (Prism is self-signed) get errSecMissingEntitlement there,
/// so it falls back to the login keychain, where the item's access list contains the app that
/// created it; builds signed with the same certificate keep the same designated requirement
/// and read it without prompting.
nonisolated enum KeychainKey {
    struct KeychainError: Error, CustomStringConvertible {
        let status: OSStatus
        var description: String {
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "OSStatus \(status)"
            return "\(message) (\(status))"
        }
    }

    static let account = "history-encryption-key"

    static func loadOrCreate(service: String) throws -> SymmetricKey {
        for dataProtection in [true, false] {
            switch read(service: service, dataProtection: dataProtection) {
            case .success(let key): return key
            case .failure(let error) where error.status == errSecItemNotFound: continue
            case .failure(let error) where error.status == errSecMissingEntitlement: continue
            case .failure(let error): throw error
            }
        }
        let key = PayloadCipher.randomKey()
        let bytes = key.withUnsafeBytes { Data($0) }
        var status = add(bytes, service: service, dataProtection: true)
        if status == errSecMissingEntitlement {
            status = add(bytes, service: service, dataProtection: false)
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
        return key
    }

    /// Removes the key (used only by test runs with their own service name).
    static func delete(service: String) {
        for dataProtection in [true, false] {
            var query = baseQuery(service: service)
            if dataProtection { query[kSecUseDataProtectionKeychain as String] = true }
            SecItemDelete(query as CFDictionary)
        }
    }

    private static func baseQuery(service: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: account]
    }

    private static func read(service: String, dataProtection: Bool) -> Result<SymmetricKey, KeychainError> {
        var query = baseQuery(service: service)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        if dataProtection { query[kSecUseDataProtectionKeychain as String] = true }
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return .failure(KeychainError(status: status)) }
        guard let data = result as? Data, data.count == 32 else {
            return .failure(KeychainError(status: errSecDecode))
        }
        return .success(SymmetricKey(data: data))
    }

    private static func add(_ data: Data, service: String, dataProtection: Bool) -> OSStatus {
        var attributes = baseQuery(service: service)
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        attributes[kSecAttrLabel as String] = "Prism history key"
        attributes[kSecAttrDescription as String] = "Encrypts Prism's clipboard history at rest"
        if dataProtection { attributes[kSecUseDataProtectionKeychain as String] = true }
        return SecItemAdd(attributes as CFDictionary, nil)
    }
}
