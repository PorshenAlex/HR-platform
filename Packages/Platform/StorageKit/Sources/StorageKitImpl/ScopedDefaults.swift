import Foundation
import StorageKitAPI

@MainActor
public struct ScopedDefaults: ScopedPreferences {
    private let defaults: UserDefaults
    private let prefix: String

    public init(namespace: String, scope: String, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        prefix = "scoped." + storagePrefix(namespace, scope) + "."
    }

    public func read<T>(_ key: StorageKey<T>) throws -> T? {
        guard let object = defaults.object(forKey: prefix + key.name) else { return nil }
        guard let data = object as? Data else { throw StorageError.invalidData }
        return try JSONDecoder().decode(T.self, from: data)
    }

    public func write<T>(_ value: T, for key: StorageKey<T>) throws {
        defaults.set(try JSONEncoder().encode(value), forKey: prefix + key.name)
    }

    public func remove<T>(_ key: StorageKey<T>) {
        defaults.removeObject(forKey: prefix + key.name)
    }

    public func clear() {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }
}

func storagePrefix(_ namespace: String, _ scope: String) -> String {
    precondition(!namespace.isEmpty && !scope.isEmpty)
    return [namespace, scope].map { Data($0.utf8).base64EncodedString() }.joined(separator: ".")
}
