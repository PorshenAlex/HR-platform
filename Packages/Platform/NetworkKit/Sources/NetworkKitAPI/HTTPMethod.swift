import Foundation

/// HTTP-метод запроса, представляется в `URLRequest.httpMethod` своим `rawValue`.
public enum HTTPMethod: String, Sendable, Hashable, CaseIterable {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case patch = "PATCH"
    case delete = "DELETE"
}
