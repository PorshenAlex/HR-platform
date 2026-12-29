import Foundation
import Network
import NetworkKitAPI

@MainActor
public final class NetworkReachabilityMonitor: NetworkReachability {
    public private(set) var current = NetworkPath(.unknown)
    private var sinks: [UUID: AsyncStream<NetworkPath>.Continuation] = [:]
    private var task: Task<Void, Never>?

    public convenience init() {
        let monitor = NWPathMonitor()
        let (events, sink) = AsyncStream<NetworkPath>.makeStream()
        sink.onTermination = { _ in monitor.cancel() }
        monitor.pathUpdateHandler = { path in
            let kind: NetworkPath.Connection
            if path.status != .satisfied { kind = .offline }
            else if path.usesInterfaceType(.wifi) { kind = .wifi }
            else if path.usesInterfaceType(.cellular) { kind = .cellular }
            else if path.usesInterfaceType(.wiredEthernet) { kind = .wired }
            else { kind = .other }
            sink.yield(NetworkPath(kind, expensive: path.isExpensive, constrained: path.isConstrained))
        }
        self.init(events: events)
        monitor.start(queue: DispatchQueue(label: "network.reachability"))
    }

    public init(events: AsyncStream<NetworkPath>) {
        task = Task { [weak self] in
            for await path in events {
                guard let self, task != nil else { break }
                guard current != path else { continue }
                current = path
                for sink in sinks.values { sink.yield(path) }
            }
            self?.stop()
        }
    }

    public var updates: AsyncStream<NetworkPath> {
        let (events, sink) = AsyncStream<NetworkPath>.makeStream(bufferingPolicy: .bufferingNewest(1))
        guard task != nil else { sink.finish(); return events }
        let id = UUID()
        sinks[id] = sink
        sink.onTermination = { [weak self] _ in
            Task { @MainActor in self?.sinks[id] = nil }
        }
        sink.yield(current)
        return events
    }

    public func stop() {
        task?.cancel()
        task = nil
        for sink in sinks.values { sink.finish() }
        sinks.removeAll()
    }

    deinit {
        task?.cancel()
        for sink in sinks.values { sink.finish() }
    }
}
