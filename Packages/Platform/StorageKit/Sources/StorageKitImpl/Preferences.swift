import Foundation
import StorageKitAPI

@MainActor
public struct Preferences: PreferencesStoring {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func isEnabled(_ flag: Feature) -> Bool {
        defaults.bool(forKey: flag.rawValue)
    }

    public func set(_ enabled: Bool, for flag: Feature) {
        defaults.set(enabled, forKey: flag.rawValue)
    }

    public func value<Value: Decodable>(_ type: Value.Type, forKey key: String) -> Value? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    public func save<Value: Encodable>(_ value: Value, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}
