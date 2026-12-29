import Foundation

public indirect enum RemoteConfigJSON: Sendable, Equatable, Codable {

    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([RemoteConfigJSON])
    case object([String: RemoteConfigJSON])

    // MARK: - Доступ к значению

    public var boolValue: Bool? {
        guard case let .bool(value) = self else { return nil }
        return value
    }

    public var numberValue: Double? {
        guard case let .number(value) = self else { return nil }
        return value
    }

    public var stringValue: String? {
        guard case let .string(value) = self else { return nil }
        return value
    }

    public var arrayValue: [RemoteConfigJSON]? {
        guard case let .array(value) = self else { return nil }
        return value
    }

    public var objectValue: [String: RemoteConfigJSON]? {
        guard case let .object(value) = self else { return nil }
        return value
    }

    /// JSON object or array.
    public var isContainer: Bool {
        switch self {
        case .array, .object: return true
        default: return false
        }
    }

    // MARK: - Декодирование в модель потребителя

    /// Собирает из дерева типизированную модель.
    ///
    /// Реализовано через ре-сериализацию: дерево кодируется в `Data` и
    /// декодируется целевым типом. Это дороже прямого обхода, но конфиг читают
    /// единицы раз за сессию, зато потребитель пишет обычный `Decodable`.
    public func decode<T: Decodable>(
        _ type: T.Type,
        decoder: JSONDecoder = JSONDecoder()
    ) throws -> T {
        let data = try JSONEncoder().encode(self)
        return try decoder.decode(T.self, from: data)
    }

    public var displayValue: String {
        if case let .string(text) = self { return text }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let data = try? encoder.encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    public enum Kind: Sendable { case null, bool, number, string, array, object }

    public var kind: Kind {
        switch self {
        case .null: .null
        case .bool: .bool
        case .number: .number
        case .string: .string
        case .array: .array
        case .object: .object
        }
    }

    // MARK: - Codable

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([RemoteConfigJSON].self) {
            self = .array(value)
        } else if let value = try? container.decode([String: RemoteConfigJSON].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported JSON value"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null:
            try container.encodeNil()
        case let .bool(value):
            try container.encode(value)
        case let .number(value):
            try container.encode(value)
        case let .string(value):
            try container.encode(value)
        case let .array(value):
            try container.encode(value)
        case let .object(value):
            try container.encode(value)
        }
    }
}
