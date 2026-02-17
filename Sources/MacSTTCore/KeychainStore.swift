import Foundation
import Security

public enum KeychainStoreError: Error, Equatable {
    case unexpectedStatus(OSStatus)
    case invalidData
}

public protocol APIKeyStore {
    func save(apiKey: String) throws
    func readAPIKey() throws -> String?
}

public final class InMemoryKeychainStore: APIKeyStore {
    private var value: String?

    public init() {}

    public func save(apiKey: String) throws {
        value = apiKey
    }

    public func readAPIKey() throws -> String? {
        value
    }
}

public final class KeychainStore: APIKeyStore {
    private let service: String
    private let account: String

    public init(service: String = "com.macstt.app", account: String = "openai_api_key") {
        self.service = service
        self.account = account
    }

    public func save(apiKey: String) throws {
        let data = Data(apiKey.utf8)

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        SecItemDelete(baseQuery as CFDictionary)

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data

        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }

    public func readAPIKey() throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecReturnData as String: true
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecItemNotFound {
            return nil
        }

        guard status == errSecSuccess else {
            throw KeychainStoreError.unexpectedStatus(status)
        }

        guard let data = item as? Data,
              let value = String(data: data, encoding: .utf8) else {
            throw KeychainStoreError.invalidData
        }

        return value
    }
}
