import EntityStoreAPI
import Foundation

/// Create a fresh store for each account. Revisions are monotonic per identifier.
public actor EntityStore<ID: Hashable & Sendable, Value: Sendable>: EntityStoring {
    public private(set) var snapshot: [ID: Value] = [:]
    private var versions: [ID: UInt64] = [:]
    private var all: [UUID: AsyncStream<[ID: Value]>.Continuation] = [:]
    private var individual: [ID: [UUID: AsyncStream<Value?>.Continuation]] = [:]
    private var closed = false

    public init() {}

    @discardableResult
    public func apply(_ mutations: [EntityMutation<ID, Value>]) -> Set<ID> {
        guard !closed else { return [] }
        var changed = Set<ID>()
        for mutation in mutations {
            let id = mutation.id
            if let previous = versions[id], previous >= mutation.version { continue }
            versions[id] = mutation.version
            switch mutation {
            case .upsert(_, let value, _): snapshot[id] = value
            case .remove: snapshot[id] = nil
            }
            changed.insert(id)
        }
        guard !changed.isEmpty else { return [] }
        for sink in all.values { sink.yield(snapshot) }
        for id in changed {
            guard let subscribers = individual[id] else { continue }
            for sink in subscribers.values { sink.yield(snapshot[id]) }
        }
        return changed
    }

    public func stream() -> AsyncStream<[ID: Value]> {
        let token = UUID()
        let (stream, sink) = AsyncStream<[ID: Value]>.makeStream(bufferingPolicy: .bufferingNewest(1))
        guard !closed else { sink.finish(); return stream }
        all[token] = sink
        sink.onTermination = { [weak self] _ in
            Task { await self?.unsubscribe(token, id: nil) }
        }
        sink.yield(snapshot)
        return stream
    }

    public func stream(id: ID) -> AsyncStream<Value?> {
        let token = UUID()
        let (stream, sink) = AsyncStream<Value?>.makeStream(bufferingPolicy: .bufferingNewest(1))
        guard !closed else { sink.finish(); return stream }
        individual[id, default: [:]][token] = sink
        sink.onTermination = { [weak self] _ in
            Task { await self?.unsubscribe(token, id: id) }
        }
        sink.yield(snapshot[id])
        return stream
    }

    private func unsubscribe(_ token: UUID, id: ID?) {
        guard let id else { all[token] = nil; return }
        individual[id]?[token] = nil
        if individual[id]?.isEmpty == true { individual[id] = nil }
    }

    public func invalidate() {
        closed = true
        versions.removeAll()
        snapshot.removeAll()
        for sink in all.values {
            sink.yield([:])
            sink.finish()
        }
        for group in individual.values {
            for sink in group.values {
                sink.yield(nil)
                sink.finish()
            }
        }
        all.removeAll()
        individual.removeAll()
    }

    deinit {
        for sink in all.values { sink.finish() }
        for group in individual.values {
            for sink in group.values { sink.finish() }
        }
    }
}
