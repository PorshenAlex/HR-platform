import FoundationKitAPI
import FoundationKitTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let mock = RecordingSleeper()
    try await mock.sleep(for: .seconds(1))
    #expect(await mock.delays == [.seconds(1)])
}
