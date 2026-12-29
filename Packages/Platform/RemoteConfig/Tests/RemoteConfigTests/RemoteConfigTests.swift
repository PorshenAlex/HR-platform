import Foundation
import RemoteConfigAPI
import RemoteConfigImpl
import StorageKitImpl
import Testing

private actor Gate {
    var pending: [CheckedContinuation<ConfigValues, Never>] = []
    func fetch() async -> ConfigValues {
        await withCheckedContinuation { pending.append($0) }
    }
    func waitForRequests(_ count: Int) async {
        while pending.count < count { await Task.yield() }
    }
    func release(_ flag: Bool) { pending.removeLast().resume(returning: ["flag": .bool(flag)]) }
}

@MainActor
struct RemoteConfigTests {
    let defaults: ConfigValues = ["flag": .bool(false), "limit": .number(2), "layout": .object([:])]

    @Test func typedValuesAndSnapshotStream() async throws {
        let service = RemoteConfig(defaults: defaults, scope: "a") {
            ["limit": .string("1"), "flag": .bool(true), "other": .bool(true),
             "layout": .object(["items": .array([.number(1)])])]
        }
        var stream = service.updates.makeAsyncIterator()
        #expect(await stream.next() == defaults)
        #expect(await service.refresh())
        #expect(await stream.next() == service.values)
        #expect(service.isEnabled("flag"))
        #expect(service.number("limit") == 2)
        #expect(service.values["other"] == nil)
        #expect(try service.decode([String: [Int]].self, for: "layout") == ["items": [1]])
    }

    @Test func scopeAndFallback() async throws {
        let suite = UUID().uuidString
        let store = try #require(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let preferences = Preferences(defaults: store)
        let original = RemoteConfig(defaults: defaults, scope: "a", storage: preferences) { ["flag": .bool(true)] }
        #expect(await original.refresh())
        let restored = RemoteConfig(defaults: defaults, scope: "a", storage: preferences) { throw URLError(.timedOut) }
        #expect(await !restored.refresh())
        #expect(restored.isEnabled("flag"))
        #expect(RemoteConfig(defaults: defaults, scope: "b", storage: preferences).values == defaults)
        restored.invalidate()
        #expect(RemoteConfig(defaults: defaults, scope: "a", storage: preferences).values == defaults)
    }

    @Test func expiry() async throws {
        let service = RemoteConfig(defaults: defaults, scope: "a", maxAge: 0.05) { ["flag": .bool(true)] }
        #expect(await service.refresh())
        try await Task.sleep(for: .milliseconds(150))
        #expect(service.values == defaults)
    }

    @Test func lateResultsCannotReplaceNewerDataOrReviveSession() async {
        let gate = Gate()
        let service = RemoteConfig(defaults: defaults, scope: "a") { await gate.fetch() }
        let first = Task { await service.refresh() }
        await gate.waitForRequests(1)
        let second = Task { await service.refresh(force: true) }
        await gate.waitForRequests(2)
        await gate.release(true)
        #expect(await second.value)
        await gate.release(false)
        #expect(await !first.value)
        #expect(service.isEnabled("flag"))
        let last = Task { await service.refresh() }
        await gate.waitForRequests(1)
        service.invalidate()
        await gate.release(true)
        #expect(await !last.value)
        #expect(service.values == defaults)
    }

    #if DEBUG
    @Test func overridesAreTypedAndAtomic() async {
        let service = RemoteConfig(defaults: defaults, scope: "a") { ["limit": .number(4)] }
        #expect(service.apply(overrides: ["limit": .number(0)]))
        #expect(await service.refresh())
        #expect(service.number("limit") == 0)
        #expect(!service.apply(overrides: ["flag": .number(5)]))
        #expect(!service.apply(overrides: ["limit": .number(.infinity)]))
        #expect(service.number("limit") == 0)
        #expect(service.apply(overrides: [:]))
        #expect(service.number("limit") == 4)
    }
    #endif
}
