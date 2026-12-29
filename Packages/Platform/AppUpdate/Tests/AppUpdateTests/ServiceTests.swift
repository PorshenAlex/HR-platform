import AppUpdateAPI
import AppUpdateImpl
import Observation
import RemoteConfigAPI
import Testing

@MainActor @Observable
private final class Settings: ConfigReading {
    var values: ConfigValues = [:]
    var updates: AsyncStream<ConfigValues> { AsyncStream { $0.finish() } }
}

@MainActor
@Test func observesChangesAndIgnoresUnsafeLinks() {
    let config = Settings()
    let service = ConfigAppUpdateService(config: config, key: "update", current: AppVersion("2.0"))
    #expect(service.requirement == .none)
    config.values["update"] = .object([
        "min_version": .string("2.1"),
        "url_for_update": .string("file:///tmp/file")
    ])
    #expect(service.requirement == .hard(AppUpdatePrompt(latestVersion: nil, updateURL: nil)))
    config.values["update"] = .number(2)
    #expect(service.requirement == .none)
}
