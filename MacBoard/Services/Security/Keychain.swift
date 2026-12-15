import Foundation
import Security

enum Keychain {
    private static let service = "com.chenxi.macboard"

    static func read(_ account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else {
            return nil
        }
        guard
            let data = result as? Data,
            let value = String(data: data, encoding: .utf8)
        else { return nil }
        return value
    }

    static func write(_ value: String, account: String) throws {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]

        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecSuccess { return }

        guard status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }

        var newItem = query
        newItem[kSecValueData as String] = data
        newItem[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock

        let addStatus = SecItemAdd(newItem as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainError(status: addStatus)
        }
    }

    static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

struct KeychainError: LocalizedError {
    let status: OSStatus
    var errorDescription: String? {
        if let message = SecCopyErrorMessageString(status, nil) as String? {
            return "钥匙串错误：\(message)"
        }
        return "钥匙串错误（\(status)）"
    }
}

enum CredentialKey {
    static let deepSeekAPIKey = "deepseek.api-key"
    static let volcAccessKey = "volcengine.access-key"
    static let volcSecretKey = "volcengine.secret-key"
    static let aliyunAccessKey = "aliyun.access-key"
    static let aliyunSecretKey = "aliyun.secret-key"
}

struct Credentials {
    var deepSeekAPIKey = Keychain.read(CredentialKey.deepSeekAPIKey) ?? ""
    var volcAccessKey = Keychain.read(CredentialKey.volcAccessKey) ?? ""
    var volcSecretKey = Keychain.read(CredentialKey.volcSecretKey) ?? ""
    var aliyunAccessKey = Keychain.read(CredentialKey.aliyunAccessKey) ?? ""
    var aliyunSecretKey = Keychain.read(CredentialKey.aliyunSecretKey) ?? ""
}
