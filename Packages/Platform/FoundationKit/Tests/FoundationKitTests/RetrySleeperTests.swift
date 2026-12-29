import Foundation
import Testing
import FoundationKitAPI

@Suite("RecordingRetrySleeper")
struct RetrySleeperTests {

    @Test("records every requested duration, in call order, without real sleeping")
    func recordsDurationsInOrder() async throws {
        let sleeper = RecordingRetrySleeper()

        try await sleeper.sleep(for: .seconds(1))
        try await sleeper.sleep(for: .milliseconds(250))
        try await sleeper.sleep(for: .seconds(3))

        #expect(sleeper.recorded == [.seconds(1), .milliseconds(250), .seconds(3)])
    }

    @Test("starts with an empty recorded log")
    func startsEmpty() {
        let sleeper = RecordingRetrySleeper()
        #expect(sleeper.recorded.isEmpty)
    }

    @Test("throws CancellationError and does not record when the current Task is cancelled")
    func throwsOnCancellationWithoutRecording() async {
        let sleeper = RecordingRetrySleeper()
        let task = Task {
            try await sleeper.sleep(for: .seconds(5))
        }
        task.cancel()

        await #expect(throws: CancellationError.self) {
            try await task.value
        }
        #expect(sleeper.recorded.isEmpty)
    }
}
