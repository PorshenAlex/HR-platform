import AppUpdateAPI
import AppUpdateTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let prompt = AppUpdatePrompt(latestVersion: nil, updateURL: nil)
    let mock = MockAppUpdateService(.hard(prompt))
    #expect(mock.availableUpdate == prompt)
    mock.requirement = .none
    #expect(mock.requirement == .none)
}
