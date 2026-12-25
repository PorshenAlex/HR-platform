import Foundation

@MainActor
public struct Preferences {
    let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public enum Feature: String {
        case diagnosticFile = "pulse.flags.diagnosticFile"
    }

    public func isEnabled(_ flag: Feature) -> Bool {
        defaults.bool(forKey: flag.rawValue)
    }

    public func set(_ enabled: Bool, for flag: Feature) {
        defaults.set(enabled, forKey: flag.rawValue)
    }
}
