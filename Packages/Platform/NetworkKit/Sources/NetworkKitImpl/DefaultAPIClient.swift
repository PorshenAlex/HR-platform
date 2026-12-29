import Foundation
import NetworkKitAPI

public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw NetworkError.transport(.badServerResponse) }
        return (data, http)
    }
}

public struct DefaultAPIClient: APIClient {
    private let baseURL: URL
    private let httpClient: any HTTPClient
    private let adapters: [any RequestAdapter]
    private let makeDecoder: @Sendable () -> JSONDecoder
    private let errorMapper: (any ErrorPayloadMapper)?

    public init(
        baseURL: URL,
        httpClient: any HTTPClient,
        adapters: [any RequestAdapter] = [RequestIDAdapter()],
        errorMapper: (any ErrorPayloadMapper)? = nil,
        makeDecoder: @escaping @Sendable () -> JSONDecoder = { JSONDecoder() }
    ) {
        self.baseURL = baseURL
        self.httpClient = httpClient
        self.adapters = adapters
        self.errorMapper = errorMapper
        self.makeDecoder = makeDecoder
    }

    public func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        try Task.checkCancellation()
        let request = try await buildRequest(for: endpoint)
        try Task.checkCancellation()
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await httpClient.data(for: request)
        } catch let error as URLError {
            if error.code == .cancelled || Task.isCancelled { throw CancellationError() }
            throw NetworkError.transport(error.code)
        }
        try Task.checkCancellation()
        guard (200..<300).contains(response.statusCode) else {
            if let mapped = errorMapper?.mapError(statusCode: response.statusCode, data: data) { throw mapped }
            switch response.statusCode {
            case 401: throw NetworkError.unauthorized
            case 404: throw NetworkError.notFound
            default:
                let delay = response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init)
                throw NetworkError.server(code: response.statusCode, retryAfter: delay)
            }
        }
        if response.statusCode == 204, let empty = endpoint.noContentResponse { return empty() }
        if let empty = EmptyResponse() as? Response { return empty }
        do { return try makeDecoder().decode(Response.self, from: data) }
        catch { throw NetworkError.decoding }
    }

    private func buildRequest<Response>(for endpoint: Endpoint<Response>) async throws -> URLRequest {
        guard ["https", "http"].contains(baseURL.scheme?.lowercased()),
              baseURL.host != nil, baseURL.query == nil, baseURL.fragment == nil,
              !endpoint.path.contains("://"), !endpoint.path.hasPrefix("//"),
              !endpoint.path.contains("?"), !endpoint.path.contains("#"),
              !endpoint.path.split(separator: "/").contains("..") else {
            throw NetworkError.invalidRequest
        }
        let target = baseURL.appendingPathComponent(endpoint.path)
        guard var parts = URLComponents(url: target, resolvingAgainstBaseURL: false) else {
            throw NetworkError.invalidRequest
        }
        if !endpoint.query.isEmpty {
            parts.queryItems = endpoint.query
            // A literal plus must survive decoders that interpret '+' as a space.
            parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = parts.url else { throw NetworkError.invalidRequest }
        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method.rawValue
        request.httpBody = endpoint.body
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if endpoint.body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        for (name, value) in endpoint.additionalHeaders {
            request.setValue(value, forHTTPHeaderField: name)
        }
        for adapter in adapters { request = try await adapter.adapt(request) }
        return request
    }
}
