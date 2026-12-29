import Foundation

public struct ConfigKey<Value: Decodable>: Sendable {
    public let name: String
    public init(_ name: String) { self.name = name }
}

public extension ConfigReading {
    func read<T>(_ key: ConfigKey<T>) throws -> T? {
        try decode(T.self, for: key.name)
    }
}

public struct ConfigSchema: Sendable {
    public enum Issue: Error, Equatable {
        case invalidDefault(String), invalidParent(String), cycle(String), invalidVariations(String)
    }

    public let defaults: ConfigValues
    public let parents: [String: String]
    public let variations: [String: Set<String>]

    public init(
        defaults: ConfigValues, parents: [String: String] = [:], variations: [String: Set<String>] = [:]
    ) throws {
        for (key, value) in defaults {
            guard !key.isEmpty, value != .null, (try? JSONEncoder().encode(value)) != nil else {
                throw Issue.invalidDefault(key)
            }
        }
        for (key, allowed) in variations {
            guard let initial = defaults[key]?.stringValue, allowed.contains(initial) else {
                throw Issue.invalidVariations(key)
            }
        }
        for key in parents.keys {
            guard defaults[key] != nil else { throw Issue.invalidParent(key) }
            var seen: Set<String> = [key]
            var current = key
            while let parent = parents[current] {
                guard defaults[parent]?.boolValue != nil else { throw Issue.invalidParent(parent) }
                guard seen.insert(parent).inserted else { throw Issue.cycle(parent) }
                current = parent
            }
        }
        self.defaults = defaults
        self.parents = parents
        self.variations = variations
    }

    public func blockingParent(of key: String, in raw: ConfigValues) -> String? {
        var current = key
        while let parent = parents[current] {
            if raw[parent]?.boolValue != true { return parent }
            current = parent
        }
        return nil
    }

    public func accepts(_ value: RemoteConfigJSON, for key: String) -> Bool {
        guard defaults[key]?.kind == value.kind else { return false }
        if let allowed = variations[key] {
            guard let string = value.stringValue else { return false }
            return allowed.contains(string)
        }
        return (try? JSONEncoder().encode(value)) != nil
    }

    public func effectiveValues(_ raw: ConfigValues) -> ConfigValues {
        var result = raw
        for key in parents.keys where blockingParent(of: key, in: raw) != nil {
            result[key] = defaults[key]?.boolValue != nil ? .bool(false) : defaults[key]
        }
        return result
    }
}
