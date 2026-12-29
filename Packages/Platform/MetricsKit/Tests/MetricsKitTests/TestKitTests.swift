import MetricsKitAPI
import MetricsKitTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let mock = RecordingMetrics()
    let event = MetricEvent(name: "load", elapsedMs: 2)
    await mock.record(event)
    await mock.flush()
    await mock.invalidate()
    #expect(await mock.events == [event])
    #expect(await mock.flushCount == 1)
    #expect(await mock.record(event) == false)
}
