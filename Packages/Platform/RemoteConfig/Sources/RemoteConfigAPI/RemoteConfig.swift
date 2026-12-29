import Foundation
import Observation

public typealias ConfigValues = [String: RemoteConfigJSON]

/// A source returns a complete snapshot. An absent key reverts to its default.
public typealias ConfigLoader = @Sendable () async throws -> ConfigValues

@MainActor
public protocol ConfigReading: AnyObject, Observable {
    var values: ConfigValues { get }
    var updates: AsyncStream<ConfigValues> { get }
}

public extension ConfigReading {
    func isEnabled(_ key: String) -> Bool { values[key]?.boolValue ?? false }
    func string(_ key: String) -> String? { values[key]?.stringValue }
    func number(_ key: String) -> Double? { values[key]?.numberValue }
    func decode<T: Decodable>(_ type: T.Type, for key: String) throws -> T? {
        try values[key]?.decode(type)
    }
}

@MainActor
public protocol ConfigChangeReporting: ConfigReading {
    var changedKeys: AsyncStream<Set<String>> { get }
}

@MainActor
public protocol RemoteConfigService: ConfigReading {
    @discardableResult func refresh(force: Bool) async -> Bool
    /// Permanently close this instance and clear its scoped data.
    func invalidate()
}

#if DEBUG
@MainActor
public protocol ConfigEditing: ConfigReading {
    var schema: ConfigSchema { get }
    var defaults: ConfigValues { get }
    var remote: ConfigValues { get }
    var overrides: ConfigValues { get }
    var updatedAt: Date? { get }
    /// Replace all overrides atomically. An unknown key or incorrect type rejects the edit.
    @discardableResult func apply(overrides: ConfigValues) -> Bool
}
#endif
