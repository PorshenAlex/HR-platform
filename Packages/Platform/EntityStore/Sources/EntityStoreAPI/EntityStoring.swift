public enum EntityMutation<ID: Hashable & Sendable, Value: Sendable>: Sendable {
    case upsert(ID, Value, version: UInt64)
    case remove(ID, version: UInt64)

    public var id: ID {
        switch self {
        case .upsert(let id, _, _), .remove(let id, _): id
        }
    }

    public var version: UInt64 {
        switch self {
        case .upsert(_, _, let version), .remove(_, let version): version
        }
    }
}

public protocol EntityStoring<ID, Value>: Actor {
    associatedtype ID: Hashable & Sendable
    associatedtype Value: Sendable

    var snapshot: [ID: Value] { get }
    @discardableResult func apply(_ mutations: [EntityMutation<ID, Value>]) -> Set<ID>
    func stream() -> AsyncStream<[ID: Value]>
    func stream(id: ID) -> AsyncStream<Value?>
    func invalidate()
}
