import AppUpdateAPI
import AppUpdateImpl
import Foundation
import RemoteConfigAPI
import RemoteConfigTestKit
import StorageKitImpl
import Testing

@MainActor @Test func softDismissalSurvivesRestartButNotNewTargetOrHardPolicy() async throws {
    let suite = UUID().uuidString
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let storage = ScopedDefaults(namespace: "update", scope: "a", defaults: defaults)
    func rules(_ latest: String, force: Bool = false) -> ConfigValues {
        ["rules": .object(["current_version": .string(latest),
                           force ? "force_update_version" : "soft_update_version": .string("1")])]
    }
    let config = MockRemoteConfigService(rules("2"))
    func service() -> ConfigAppUpdateService {
        ConfigAppUpdateService(config: config, key: "rules", current: AppVersion("1"), storage: storage)
    }
    let active = service()
    var events = active.requirements.makeAsyncIterator()
    let prompt = try #require(active.availableUpdate)
    #expect(await events.next() == .soft(prompt))
    try active.dismiss(prompt)
    #expect(await events.next() == AppUpdateRequirement.none)
    #expect(service().requirement == .none)
    #expect(active.availableUpdate == prompt)
    config.publish(rules("2", force: true))
    #expect(await events.next() == .hard(prompt))
    try active.dismiss(prompt)
    #expect(active.requirement == .hard(prompt))
    config.publish(rules("3"))
    let newer = try #require(active.availableUpdate)
    #expect(await events.next() == .soft(newer))
    try active.dismiss(prompt)
    #expect(active.requirement == .soft(newer))
    config.invalidate()
    #expect(await events.next() == nil)
}

@MainActor @Test func softPromptReturnsAfterInterval() async throws {
    let config = MockRemoteConfigService(["update": .object(["soft_update_version": .string("1")])])
    let service = ConfigAppUpdateService(config: config, key: "update", current: AppVersion("1"), repeatAfter: 0.05)
    let prompt = try #require(service.requirement.prompt)
    var events = service.requirements.makeAsyncIterator()
    try service.dismiss(prompt)
    #expect(await events.next() == AppUpdateRequirement.none)
    #expect(await events.next() == .soft(prompt))
}
