import Foundation
import StorageKit
import Testing

struct StorageTests {
    #if DEBUG
    @MainActor @Test func debugSettingsRoundTripAndInvalidDataFallsBack() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.debugSettings == DebugSettings())
        var value = DebugSettings()
        value.authorization.stand = .uat
        value.authorization.vpn = true
        value.authorization.passwordless = true
        value.appearance = .dark
        value.lockDelay = .minute
        #if targetEnvironment(simulator)
        value.demoFirst = true
        value.scenario = .offline
        #endif
        preferences.saveDebugSettings(value)
        #expect(Preferences(defaults: defaults).debugSettings == value)
        defaults.set(Data("bad".utf8), forKey: "pulse.debug.settings.v1")
        #expect(preferences.debugSettings == DebugSettings())
    }

    @Test func canReadAndClearJournal() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = DiagnosticFile(directory: root)
        #expect(try await file.read().isEmpty)
        try await file.append(Data("event".utf8))
        #expect(try await file.read() == Data("event\n".utf8))
        try await file.clear()
        try await file.clear()
        #expect(try await file.read().isEmpty)
    }
    #endif

    @MainActor @Test func diagnosticFileIsOptIn() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: defaults)
        #expect(!preferences.isEnabled(.diagnosticFile))
        preferences.set(true, for: .diagnosticFile)
        #expect(Preferences(defaults: defaults).isEnabled(.diagnosticFile))
    }

    @Test func journalRotatesAndRetainsOnlyCompleteEvents() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let manager = FileManager.default
        try manager.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: root) }
        let file = DiagnosticFile(directory: root, maxBytes: 16)
        try await file.append(Data(#"{"event":1}"#.utf8))
        try await file.append(Data(#"{"event":2}"#.utf8))
        try await file.append(Data(repeating: 1, count: 32))
        let lines = try String(contentsOf: root.appending(path: "pulse-events.jsonl"), encoding: .utf8)
        #expect(lines == "{\"event\":2}\n")
    }
}
