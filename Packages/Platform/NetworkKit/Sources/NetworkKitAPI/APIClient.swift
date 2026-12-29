import Foundation

public protocol APIClient: Sendable {
    func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response
}

public struct EmptyResponse: Decodable, Sendable, Equatable {
    public init() {}
    public init(from decoder: Decoder) throws {}
}

public enum NetworkError: Error, Equatable, Sendable {
    case invalidRequest
    case transport(URLError.Code)
    case unauthorized
    case notFound
    case server(code: Int, retryAfter: TimeInterval?)
    case decoding
}

/// Path is relative to the configured API base. Put all parameters in query.
public struct Endpoint<Response: Decodable & Sendable>: Sendable {
    public let method: HTTPMethod
    public let path: String
    public let query: [URLQueryItem]
    public let body: Data?
    public let additionalHeaders: [String: String]
    public let noContentResponse: (@Sendable () -> Response)?

    public init(
        method: HTTPMethod = .get,
        path: String,
        query: [URLQueryItem] = [],
        body: Data? = nil,
        additionalHeaders: [String: String] = [:],
        noContentResponse: (@Sendable () -> Response)? = nil
    ) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
        self.additionalHeaders = additionalHeaders
        self.noContentResponse = noContentResponse
    }
}
