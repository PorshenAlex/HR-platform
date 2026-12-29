import MetricsKitAPI

public actor RecordingMetrics: MetricsService {
    public private(set) var events: [MetricEvent] = []
    public private(set) var flushCount = 0
    private var closed = false
    private let accepts: Bool

    public init(accepts: Bool = true) { self.accepts = accepts }

    @discardableResult public func record(_ event: MetricEvent) -> Bool {
        guard accepts, !closed else { return false }
        events.append(event)
        return true
    }

    @discardableResult public func flush() -> Bool {
        guard !closed else { return false }
        flushCount += 1
        return accepts
    }

    public func invalidate() { closed = true }
}
