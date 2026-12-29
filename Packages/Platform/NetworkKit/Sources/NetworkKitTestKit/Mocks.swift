import Foundation
import NetworkKitAPI

/// One step is reserved per request, even when cancelled during the delay.
public actor MockHTTPClient: HTTPClient {
    public enum Step: Sendable {
        case response(Int, body: Data = Data(), headers: [String: String] = [:])
        case failure(URLError.Code)
    }

    public enum ScriptError: Error { case exhausted, invalidResponse }

    public private(set) var requests: [URLRequest] = []
    private var steps: ArraySlice<Step>
    private let delay: Duration

    public init(_ steps: [Step], delay: Duration = .zero) {
        self.steps = steps[...]
        self.delay = delay
    }

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try Task.checkCancellation()
        requests.append(request)
        guard let step = steps.popFirst() else { throw ScriptError.exhausted }
        if delay > .zero { try await Task.sleep(for: delay) }
        switch step {
        case .failure(let code):
            throw URLError(code)
        case let .response(code, body, headers):
            guard let url = request.url, let response = HTTPURLResponse(
                url: url, statusCode: code, httpVersion: nil, headerFields: headers
            ) else { throw ScriptError.invalidResponse }
            return (body, response)
        }
    }
}

public actor MockAPIClient: APIClient {
    public struct Request: Sendable {
        public let path: String
        public let method: HTTPMethod
        public let query: [URLQueryItem]
        public let body: Data?
        public let headers: [String: String]
    }

    public private(set) var requests: [Request] = []
    private let respond: @Sendable (Request) async throws -> Data

    public init(respond: @escaping @Sendable (Request) async throws -> Data) {
        self.respond = respond
    }

    public func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        try Task.checkCancellation()
        let request = Request(path: endpoint.path, method: endpoint.method, query: endpoint.query,
                              body: endpoint.body, headers: endpoint.additionalHeaders)
        requests.append(request)
        let data = try await respond(request)
        try Task.checkCancellation()
        if data.isEmpty, let empty = endpoint.noContentResponse { return empty() }
        return try JSONDecoder().decode(Response.self, from: data)
    }
}
