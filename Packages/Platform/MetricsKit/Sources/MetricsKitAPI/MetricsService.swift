public struct MetricEvent: Codable, Equatable, Sendable {
    public let name: String
    public let elapsedMs: Int

    public init(name: String, elapsedMs: Int) {
        self.name = name
        self.elapsedMs = elapsedMs
    }
}

public enum DeliveryError: Error, Sendable {
    case temporary(retryAfter: Duration? = nil)
    case rejected
}

public typealias MetricDelivery = @Sendable ([MetricEvent]) async throws -> Void

public protocol MetricsService: Actor {
    @discardableResult func record(_ event: MetricEvent) async -> Bool
    @discardableResult func flush() async -> Bool
    func invalidate()
}
