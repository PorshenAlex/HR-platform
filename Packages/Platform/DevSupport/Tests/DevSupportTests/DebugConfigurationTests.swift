#if DEBUG
import DevSupportAPI
import DevSupportImpl
import Foundation
import StorageKitImpl
import Testing

@MainActor
struct DebugConfigurationTests {
    @Test func debugSettingsRoundTripAndInvalidDataFallsBack() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        let debug = DebugConfiguration(preferences: preferences)
        #expect(debug.settings == DebugSettings())
        var value = DebugSettings()
        value.appearance = .dark
        value.lockDelay = .minute
        value.scenario = .offline
        debug.apply(value, logEnabled: true)
        let restored = DebugConfiguration(preferences: Preferences(defaults: defaults))
        #expect(restored.settings == value)
        #expect(restored.logEnabled)
        defaults.set(Data("bad".utf8), forKey: "pulse.debug.settings.v1")
        #expect(DebugConfiguration(preferences: preferences).settings == DebugSettings())
    }
}
#endif
