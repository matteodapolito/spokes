import Foundation
import Security

/// Stores small secrets: API keys (AGENTS.md: secrets live in
/// the Keychain only).
public protocol SecretStoring: Sendable {
    func string(for account: String) -> String?
    func set(_ value: String?, for account: String) throws
}

/// Generic-password items in the login keychain, readable only while the Mac is unlocked and
/// never synced to other devices through iCloud Keychain.
public struct Keychain: SecretStoring {
    public struct Failure: LocalizedError {
        public let status: OSStatus
        public var errorDescription: String? {
            String(localized: "Spokes could not save to your Keychain (error \(status)).")
        }
    }

    private let service: String

    public init(service: String = "app.getspokes.mac") {
        self.service = service
    }

    public func string(for account: String) -> String? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    public func set(_ value: String?, for account: String) throws {
        let deleted = SecItemDelete(baseQuery(account) as CFDictionary)
        guard deleted == errSecSuccess || deleted == errSecItemNotFound else { throw Failure(status: deleted) }
        guard let value, !value.isEmpty else { return }
        var query = baseQuery(account)
        query[kSecValueData as String] = Data(value.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let added = SecItemAdd(query as CFDictionary, nil)
        guard added == errSecSuccess else { throw Failure(status: added) }
    }

    private func baseQuery(_ account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
        ]
    }
}

/// An API key shown without revealing it: "sk-ant-…a3F9".
public enum SecretMask {
    public static func mask(_ secret: String) -> String {
        guard secret.count > 12 else { return String(repeating: "•", count: 8) }
        return "\(secret.prefix(6))…\(secret.suffix(4))"
    }
}
