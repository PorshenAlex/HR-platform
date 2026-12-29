import Foundation

public struct StorageKey<Value: Codable>: Sendable {
    public let name: String

    public init(_ name: String) {
        precondition(!name.isEmpty)
        self.name = name
    }
}

@MainActor
public protocol ScopedPreferences {
    func read<T>(_ key: StorageKey<T>) throws -> T?
    func write<T>(_ value: T, for key: StorageKey<T>) throws
    func remove<T>(_ key: StorageKey<T>)
    func clear()
}

public enum StorageError: Error, Equatable, Sendable {
    case invalidData
    case keychain(Int32)
}

public protocol SecretStoring: Actor {
    func read(_ account: String) throws -> Data?
    func write(_ data: Data, for account: String) throws
    func remove(_ account: String) throws
    func clear() throws
}
