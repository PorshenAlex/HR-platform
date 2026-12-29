#if DEBUG
import DevSupportAPI
import Observation
import StorageKitAPI

@MainActor @Observable
public final class DebugConfiguration: DebugConfiguring {
    private static let key = "pulse.debug.settings.v1"
    private let preferences: any PreferencesStoring
    public private(set) var settings: DebugSettings

    public init(preferences: any PreferencesStoring) {
        self.preferences = preferences
        settings = preferences.value(DebugSettings.self, forKey: Self.key) ?? DebugSettings()
    }

    public var logEnabled: Bool { preferences.isEnabled(.diagnosticFile) }

    public func apply(_ value: DebugSettings, logEnabled: Bool) {
        preferences.save(value, forKey: Self.key)
        preferences.set(logEnabled, for: .diagnosticFile)
        settings = value
    }
}
#endif
