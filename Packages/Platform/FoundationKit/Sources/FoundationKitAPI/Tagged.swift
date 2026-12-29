/// Separate identifiers with the same representation without changing their wire format.
public struct Tagged<Tag, Value>: RawRepresentable {
    public let rawValue: Value
    public init(rawValue: Value) { self.rawValue = rawValue }
}

extension Tagged: Sendable where Value: Sendable {}
extension Tagged: Equatable where Value: Equatable {}
extension Tagged: Hashable where Value: Hashable {}
extension Tagged: Codable where Value: Codable {
    public init(from decoder: Decoder) throws {
        self.init(rawValue: try Value(from: decoder))
    }

    public func encode(to encoder: Encoder) throws {
        try rawValue.encode(to: encoder)
    }
}
