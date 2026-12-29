import RemoteConfigAPI
import RemoteConfigTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let mock = MockRemoteConfigService { ["a": .bool(true)] }
    var stream = mock.updates.makeAsyncIterator()
    #expect(await stream.next() == [:])
    let refreshed = await mock.refresh(force: true)
    #expect(refreshed && mock.isEnabled("a"))
    #expect(await stream.next() == mock.values)
    mock.invalidate()
    #expect(await stream.next() == nil)
}
