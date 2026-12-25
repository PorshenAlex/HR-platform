#if DEBUG
import Foundation

public struct DebugSettings: Codable, Equatable, Sendable {
    public struct Authorization: Codable, Equatable, Sendable {
        public enum Stand: String, Codable, Sendable { case ift, dev, uat }
        public var stand: Stand = .ift
        public var vpn = false
        public var passwordless = false
    }

    public enum Appearance: String, Codable, Sendable { case system, light, dark }
    public enum LockDelay: Int, Codable, Sendable {
        case immediately = 0, minute = 60, fiveMinutes = 300, tenMinutes = 600
    }

    public var authorization = Authorization()
    public var appearance: Appearance = .system
    public var lockDelay: LockDelay = .tenMinutes

    #if targetEnvironment(simulator)
    public enum Scenario: String, Codable, Sendable { case success, denied, offline, update }
    public var demoFirst = false
    public var scenario: Scenario = .success
    #endif

    public init() {}
}

extension Preferences {
    private static let debugKey = "pulse.debug.settings.v1"

    public var debugSettings: DebugSettings {
        guard let data = defaults.data(forKey: Self.debugKey),
              let value = try? JSONDecoder().decode(DebugSettings.self, from: data)
        else { return DebugSettings() }
        return value
    }

    public func saveDebugSettings(_ value: DebugSettings) {
        defaults.set(try? JSONEncoder().encode(value), forKey: Self.debugKey)
    }
}
#endif
