import Foundation
import FoundationKitAPI
import MetricsKitAPI

/// A single FIFO queue with a bounded number of validated events, including in-flight events.
public actor BufferedMetrics: MetricsService {
    private struct Item {
        let event: MetricEvent
        let bytes: Int
    }

    private let allowedNames: Set<String>
    private let capacity: Int
    private let batchSize: Int
    private let byteLimit: Int
    private let policy: RetryPolicy
    private let deliver: MetricDelivery
    private var queue: [Item] = []
    private var worker: Task<Bool, Never>?
    private var closed = false

    public var pendingCount: Int { queue.count }
    public private(set) var droppedCount = 0

    public init(
        allowedNames: Set<String>,
        capacity: Int = 256,
        batchSize: Int = 20,
        byteLimit: Int = 32_768,
        policy: RetryPolicy = .standard,
        deliver: @escaping MetricDelivery
    ) {
        precondition(capacity > 0 && batchSize > 0 && byteLimit > 2)
        self.allowedNames = allowedNames
        self.capacity = capacity
        self.batchSize = min(batchSize, capacity)
        self.byteLimit = byteLimit
        self.policy = policy
        self.deliver = deliver
    }

    @discardableResult
    public func record(_ event: MetricEvent) async -> Bool {
        guard !closed, queue.count < capacity, event.elapsedMs >= 0,
              !event.name.isEmpty, allowedNames.contains(event.name),
              let bytes = try? JSONEncoder().encode(event).count, bytes <= byteLimit - 2 else {
            droppedCount += 1
            return false
        }
        queue.append(Item(event: event, bytes: bytes))
        if queue.count >= batchSize { await flush() }
        return true
    }

    @discardableResult
    public func flush() async -> Bool {
        guard !closed else { return false }
        if let worker { return await worker.value }
        guard !queue.isEmpty else { return true }
        let task = Task { await self.drain() }
        worker = task
        return await task.value
    }

    public func invalidate() {
        closed = true
        worker?.cancel()
        queue.removeAll()
    }

    private func drain() async -> Bool {
        defer { worker = nil }
        var success = true
        while !queue.isEmpty && !closed {
            let batch = nextBatch()
            do {
                try await withRetry(policy: policy, classify: { error in
                    if case DeliveryError.temporary(let delay) = error { return .retry(after: delay) }
                    return .stop
                }) { [deliver] _ in try await deliver(batch) }
            } catch DeliveryError.rejected {
                droppedCount += batch.count
                success = false
            } catch {
                // Keep an unconfirmed batch for the next explicit flush.
                return false
            }
            guard !closed else { return false }
            queue.removeFirst(batch.count)
        }
        return success && !closed
    }

    private func nextBatch() -> [MetricEvent] {
        var result: [MetricEvent] = []
        var bytes = 2 // JSON array brackets
        for item in queue.prefix(batchSize) {
            bytes += item.bytes + (result.isEmpty ? 0 : 1)
            guard bytes <= byteLimit else { break }
            result.append(item.event)
        }
        return result
    }
}
