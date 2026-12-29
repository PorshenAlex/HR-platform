import Foundation

public struct TransportMetric: Sendable, Equatable {
    public enum Outcome: Equatable, Sendable {
        case response(Int), failed, cancelled
    }
    public let method: HTTPMethod?
    public let outcome: Outcome
    public let elapsed: Duration
    public let receivedBytes: Int

    public init(method: HTTPMethod?, outcome: Outcome, elapsed: Duration, receivedBytes: Int) {
        self.method = method
        self.outcome = outcome
        self.elapsed = elapsed
        self.receivedBytes = receivedBytes
    }
}

/// Omit unknown names and values. Never include credentials, cookies or request IDs.
public enum HeaderRedactor {
    public static func safeFields(_ headers: [String: String]) -> [String: String] {
        var result: [String: String] = [:]
        for (name, value) in headers {
            let field = name.lowercased()
            guard ["accept", "content-type", "content-encoding"].contains(field) else { continue }
            let allowed = ["application/json", "application/octet-stream", "text/plain", "gzip", "br"]
            result[field] = allowed.contains(value.lowercased()) ? value.lowercased() : "<redacted>"
        }
        return result
    }
}
