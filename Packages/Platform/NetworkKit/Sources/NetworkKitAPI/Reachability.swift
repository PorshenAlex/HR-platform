import Foundation

public struct NetworkPath: Equatable, Sendable {
    public enum Connection: Sendable { case unknown, offline, wifi, cellular, wired, other }

    public let connection: Connection
    public let expensive: Bool
    public let constrained: Bool

    public init(_ connection: Connection, expensive: Bool = false, constrained: Bool = false) {
        self.connection = connection
        self.expensive = expensive
        self.constrained = constrained
    }

    public var online: Bool { connection != .unknown && connection != .offline }
}

@MainActor
public protocol NetworkReachability: AnyObject {
    var current: NetworkPath { get }
    var updates: AsyncStream<NetworkPath> { get }
    func stop()
}
