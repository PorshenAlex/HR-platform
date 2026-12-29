import Foundation
import Security
import StorageKitAPI

typealias KeychainQuery = [CFString: Any]

protocol KeychainDriver: Sendable {
    func copy(_ query: KeychainQuery, result: inout CFTypeRef?) -> OSStatus
    func add(_ query: KeychainQuery) -> OSStatus
    func update(_ query: KeychainQuery, _ attributes: KeychainQuery) -> OSStatus
    func delete(_ query: KeychainQuery) -> OSStatus
}

private struct SystemKeychain: KeychainDriver {
    func copy(_ query: KeychainQuery, result: inout CFTypeRef?) -> OSStatus {
        SecItemCopyMatching(query as CFDictionary, &result)
    }

    func add(_ query: KeychainQuery) -> OSStatus { SecItemAdd(query as CFDictionary, nil) }

    func update(_ query: KeychainQuery, _ attributes: KeychainQuery) -> OSStatus {
        SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
    }

    func delete(_ query: KeychainQuery) -> OSStatus { SecItemDelete(query as CFDictionary) }
}

/// Owns a single local service. No shared group or synchronizable items.
public actor KeychainStorage: SecretStoring {
    private let service: String

    private let driver: any KeychainDriver

    public init(namespace: String, scope: String) {
        self.init(namespace: namespace, scope: scope, driver: SystemKeychain())
    }

    init(namespace: String, scope: String, driver: any KeychainDriver) {
        self.driver = driver
        service = "secret." + storagePrefix(namespace, scope)
    }

    public func read(_ account: String) throws -> Data? {
        var query = match(account)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var value: CFTypeRef?
        let status = driver.copy(query, result: &value)
        if status == errSecItemNotFound { return nil }
        try check(status)
        guard let data = value as? Data else { throw StorageError.invalidData }
        return data
    }

    public func write(_ data: Data, for account: String) throws {
        let query = match(account)
        let attributes: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let item = query.merging(attributes) { _, new in new }
        let status = driver.add(item)
        if status == errSecDuplicateItem {
            try check(driver.update(query, attributes))
        } else {
            try check(status)
        }
    }

    public func remove(_ account: String) throws { try delete(match(account)) }
    public func clear() throws { try delete(match(nil)) }

    private func match(_ account: String?) -> [CFString: Any] {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrSynchronizable: false
        ]
        if let account { query[kSecAttrAccount] = account }
        return query
    }

    private func delete(_ query: [CFString: Any]) throws {
        let status = driver.delete(query)
        if status != errSecItemNotFound { try check(status) }
    }

    private func check(_ status: OSStatus) throws {
        guard status == errSecSuccess else { throw StorageError.keychain(status) }
    }
}
