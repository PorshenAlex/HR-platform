#if DEBUG
import Observation

@MainActor
public protocol DebugConfiguring: AnyObject, Observable {
    var settings: DebugSettings { get }
    var logEnabled: Bool { get }
    func apply(_ value: DebugSettings, logEnabled: Bool)
}

public struct DebugSettings: Codable, Equatable, Sendable {
    public enum Scenario: String, Codable, Sendable { case success, denied, offline, update }
    public enum Appearance: String, Codable, Sendable { case system, light, dark }
    public enum LockDelay: Int, Codable, Sendable {
        case immediately = 0, minute = 60, fiveMinutes = 300, tenMinutes = 600
    }

    public var scenario: Scenario = .success
    public var appearance: Appearance = .system
    public var lockDelay: LockDelay = .tenMinutes

    public init() {}
}
#endif
