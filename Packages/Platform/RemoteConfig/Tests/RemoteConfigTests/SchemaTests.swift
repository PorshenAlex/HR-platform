import RemoteConfigAPI
import RemoteConfigImpl
import Testing

@Test func rejectsInvalidSchema() {
    let flags: ConfigValues = ["a": .bool(true), "b": .bool(true)]
    #expect(throws: ConfigSchema.Issue.self) {
        try ConfigSchema(defaults: flags, parents: ["a": "b", "b": "a"])
    }
    #expect(throws: ConfigSchema.Issue.invalidParent("unknown")) {
        try ConfigSchema(defaults: flags, parents: ["a": "unknown"])
    }
    #expect(throws: ConfigSchema.Issue.invalidVariations("a")) {
        try ConfigSchema(defaults: flags, variations: ["a": ["x"]])
    }
}

@MainActor @Test func inheritedValuesAndChanges() async throws {
    let schema = try ConfigSchema(
        defaults: ["root": .bool(false), "child": .bool(true), "mode": .string("a")],
        parents: ["child": "root", "mode": "child"], variations: ["mode": ["a", "b"]]
    )
    let service = RemoteConfig(schema: schema, scope: "test") {
        ["root": .bool(true), "mode": .string("invalid")]
    }
    let mode = ConfigKey<String>("mode")
    #expect(service.isEnabled("child") == false)
    #expect(schema.blockingParent(of: "mode", in: schema.defaults) == "root")
    var keys = service.changedKeys.makeAsyncIterator()
    #expect(await service.refresh())
    #expect(await keys.next() == ["root", "child"])
    #expect(try service.read(mode) == "a")
    #if DEBUG
    #expect(!service.apply(overrides: ["mode": .string("bad")]))
    #expect(service.apply(overrides: ["mode": .string("b")]))
    #expect(await keys.next() == ["mode"])
    #expect(try service.read(mode) == "b")
    #expect(service.apply(overrides: ["root": .bool(false), "mode": .string("b")]))
    #expect(await keys.next() == ["child", "root", "mode"])
    #expect(try service.read(mode) == "a")
    #endif
    service.invalidate()
    for await _ in service.changedKeys { Issue.record("Unexpected change after closing") }
}
