import Foundation
import StorageKitAPI
import StorageKitImpl
import Testing

@MainActor
struct StorageTests {
    @Test func diagnosticFileIsOptIn() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences: any PreferencesStoring = Preferences(defaults: defaults)
        #expect(!preferences.isEnabled(.diagnosticFile))
        preferences.set(true, for: .diagnosticFile)
        #expect(Preferences(defaults: defaults).isEnabled(.diagnosticFile))
        #expect(defaults.bool(forKey: "pulse.flags.diagnosticFile"))
    }
}
