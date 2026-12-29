import Foundation
import FoundationKitAPI
import MetricsKitAPI
import MetricsKitImpl
import Testing

private actor Destination {
    var attempts: [[MetricEvent]] = []
    var errors: [DeliveryError]
    init(_ errors: [DeliveryError] = []) { self.errors = errors }

    func deliver(_ batch: [MetricEvent]) throws {
        attempts.append(batch)
        if !errors.isEmpty { throw errors.removeFirst() }
    }
}

struct BufferedMetricsTests {
    private let event = MetricEvent(name: "load", elapsedMs: 10)

    @Test func splitsByBytesAndRejectsUnregisteredData() async throws {
        let sink = Destination()
        let maxSize = try JSONEncoder().encode([event]).count
        let metrics = BufferedMetrics(allowedNames: ["load"], batchSize: 2, byteLimit: maxSize) {
            try await sink.deliver($0)
        }
        #expect(await !metrics.record(.init(name: "unknown", elapsedMs: 0)))
        #expect(await !metrics.record(.init(name: "load", elapsedMs: -1)))
        #expect(await !metrics.record(.init(name: "load", elapsedMs: 12345)))
        #expect(await metrics.record(event))
        #expect(await metrics.record(event))
        #expect(await sink.attempts == [[event], [event]])
        #expect(await metrics.droppedCount == 3)
    }

    @Test func boundsRetriesAndRetainsFailedBatch() async {
        let sink = Destination([.temporary(), .temporary()])
        let metrics = BufferedMetrics(
            allowedNames: ["load"], capacity: 1, policy: RetryPolicy(maxAttempts: 2, delay: 0)
        ) { try await sink.deliver($0) }
        await metrics.record(event)
        #expect(await sink.attempts.count == 2)
        #expect(await metrics.pendingCount == 1)
        #expect(await !metrics.record(event))
        #expect(await metrics.flush())
        #expect(await metrics.pendingCount == 0)
        #expect(await sink.attempts.count == 3)
    }

    @Test func rejectionDoesNotBlockQueueAndInvalidationStopsDelivery() async {
        let sink = Destination([.rejected])
        let metrics = BufferedMetrics(allowedNames: ["load"], batchSize: 1) { try await sink.deliver($0) }
        await metrics.record(event)
        await metrics.record(event)
        #expect(await metrics.pendingCount == 0)
        #expect(await metrics.droppedCount == 1)
        await metrics.invalidate()
        #expect(await !metrics.record(event))
        #expect(await sink.attempts.count == 2)
    }

    @Test func overlappingFlushesShareOneDelivery() async {
        let sink = Destination()
        let metrics = BufferedMetrics(allowedNames: ["load"]) { batch in
            try await Task.sleep(for: .milliseconds(15))
            try await sink.deliver(batch)
        }
        await metrics.record(event)
        async let a = metrics.flush()
        async let b = metrics.flush()
        let result = await (a, b)
        #expect(result.0 && result.1)
        #expect(await sink.attempts == [[event]])
    }
}
