public enum Feature: String, Sendable {
    case diagnosticFile = "pulse.flags.diagnosticFile"
}

@MainActor
public protocol PreferencesStoring {
    func isEnabled(_ flag: Feature) -> Bool
    func set(_ enabled: Bool, for flag: Feature)
    func value<Value: Decodable>(_ type: Value.Type, forKey key: String) -> Value?
    func save<Value: Encodable>(_ value: Value, forKey key: String)
}
