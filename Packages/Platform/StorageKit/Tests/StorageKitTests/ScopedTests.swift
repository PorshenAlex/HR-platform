import Foundation
import StorageKitAPI
import Security
@testable import StorageKitImpl
import Testing

@MainActor @Test func scopedPreferencesAreIndependent() throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let a = ScopedDefaults(namespace: "a.b", scope: "c", defaults: defaults)
    let b = ScopedDefaults(namespace: "a", scope: "b.c", defaults: defaults)
    let key = StorageKey<Int>("count")
    #expect(try a.read(key) == nil)
    try a.write(1, for: key)
    try b.write(2, for: key)
    #expect(throws: DecodingError.self) { try a.read(StorageKey<String>("count")) }
    a.clear()
    #expect(try a.read(key) == nil)
    #expect(try b.read(key) == 2)
    b.remove(key)
    #expect(try b.read(key) == nil)
}

private struct Driver: KeychainDriver {
    let expectedService: String

    func copy(_ query: KeychainQuery, result: inout CFTypeRef?) -> OSStatus {
        #expect(query[kSecAttrService] as? String == expectedService)
        #expect(query[kSecReturnData] as? Bool == true)
        if query[kSecAttrAccount] as? String == "absent" { return errSecItemNotFound }
        result = Data([1]) as CFData
        return errSecSuccess
    }

    func add(_ query: KeychainQuery) -> OSStatus {
        #expect(query[kSecAttrService] as? String == expectedService)
        #expect(query[kSecAttrAccessible] as? String == kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
        #expect(query[kSecAttrSynchronizable] as? Bool == false)
        return errSecDuplicateItem
    }

    func update(_ query: KeychainQuery, _ attributes: KeychainQuery) -> OSStatus {
        #expect(query[kSecAttrAccount] as? String == "sample")
        #expect(attributes[kSecValueData] as? Data == Data([2]))
        return errSecInteractionNotAllowed
    }

    func delete(_ query: KeychainQuery) -> OSStatus {
        #expect(query[kSecAttrService] as? String == expectedService)
        if query[kSecAttrAccount] != nil { return errSecItemNotFound }
        return errSecInteractionNotAllowed
    }
}

@Test func isolatedSecrets() async throws {
    let a = KeychainStorage(namespace: "a", scope: "b", driver: Driver(expectedService: "secret.YQ==.Yg=="))
    #expect(try await a.read("sample") == Data([1]))
    #expect(try await a.read("absent") == nil)
    try await a.remove("missing")
    await #expect(throws: StorageError.keychain(errSecInteractionNotAllowed)) {
        try await a.write(Data([2]), for: "sample")
    }
    await #expect(throws: StorageError.keychain(errSecInteractionNotAllowed)) {
        try await a.clear()
    }
}
