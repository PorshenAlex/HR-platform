import Foundation
import Observation
import RemoteConfigAPI

@MainActor @Observable
public final class MockRemoteConfigService: RemoteConfigService {
    public private(set) var values: ConfigValues
    public private(set) var refreshes: [Bool] = []
    @ObservationIgnored private var streams: [UUID: AsyncStream<ConfigValues>.Continuation] = [:]
    private var closed = false
    private let loader: ConfigLoader?

    public init(_ values: ConfigValues = [:], loader: ConfigLoader? = nil) {
        self.values = values
        self.loader = loader
    }

    public var updates: AsyncStream<ConfigValues> {
        let id = UUID()
        let (stream, sink) = AsyncStream<ConfigValues>.makeStream(bufferingPolicy: .bufferingNewest(1))
        guard !closed else { sink.finish(); return stream }
        streams[id] = sink
        sink.onTermination = { [weak self] _ in
            Task { @MainActor in self?.streams[id] = nil }
        }
        sink.yield(values)
        return stream
    }

    public func publish(_ snapshot: ConfigValues) {
        guard !closed, values != snapshot else { return }
        values = snapshot
        for sink in streams.values { sink.yield(values) }
    }

    public func refresh(force: Bool = false) async -> Bool {
        guard !closed else { return false }
        refreshes.append(force)
        guard let snapshot = try? await loader?(), !Task.isCancelled, !closed else { return false }
        publish(snapshot)
        return true
    }

    public func invalidate() {
        closed = true
        streams.values.forEach { $0.finish() }
        streams.removeAll()
    }
}
