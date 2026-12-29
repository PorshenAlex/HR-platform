import Foundation
import FoundationKitAPI
import NetworkKitAPI
import NetworkKitImpl
import Testing

private actor Stub: HTTPClient {
    var requests: [URLRequest] = []
    var codes: [Int]
    let data: Data
    init(_ codes: [Int], body: String = "true") {
        self.codes = codes
        data = Data(body.utf8)
    }

    func data(for request: URLRequest) throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let url = try #require(request.url)
        let code = try #require(codes.first)
        codes.removeFirst()
        let response = try #require(HTTPURLResponse(
            url: url, statusCode: code, httpVersion: nil, headerFields: ["Retry-After": "2"]
        ))
        return (data, response)
    }
}

private actor Recorder: RetrySleeper {
    var delays: [Duration] = []
    func sleep(for duration: Duration) { delays.append(duration) }
}

struct NetworkTests {
    private let base = URL(string: "https://example.org/api")!

    @Test func queryAndHeaders() async throws {
        let stub = Stub([200])
        let client = DefaultAPIClient(
            baseURL: base, httpClient: stub,
            adapters: [RequestIDAdapter(), BearerTokenAdapter { "test" }]
        )
        let endpoint = Endpoint<Bool>(
            path: "/search", query: [.init(name: "q", value: "Анна & +7")],
            additionalHeaders: ["X-Request-Id": "existing"]
        )
        #expect(try await client.send(endpoint))
        let request = try #require(await stub.requests.first)
        let url = try #require(request.url)
        #expect(url.path == "/api/search")
        #expect(url.absoluteString.contains("%2B7"))
        #expect(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems == endpoint.query)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test")
        #expect(request.value(forHTTPHeaderField: "X-Request-ID") == "existing")
    }

    @Test func retryOnlyTransientReads() async throws {
        let stub = Stub([429, 200, 503, 401])
        let recorder = Recorder()
        let client = RetryingAPIClient(
            wrapping: DefaultAPIClient(baseURL: base, httpClient: stub), sleeper: recorder
        )
        #expect(try await client.send(Endpoint<Bool>(path: "read")))
        await #expect(throws: NetworkError.server(code: 503, retryAfter: 2)) {
            try await client.send(Endpoint<Bool>(method: .post, path: "save"))
        }
        await #expect(throws: NetworkError.unauthorized) {
            try await client.send(Endpoint<Bool>(path: "read"))
        }
        #expect(await recorder.delays == [.seconds(2)])
        #expect(await stub.requests.count == 4)
    }

    @Test func emptyAndInvalidResponses() async throws {
        let stub = Stub([204, 200, 200], body: "")
        let client = DefaultAPIClient(baseURL: base, httpClient: stub)
        #expect(try await client.send(Endpoint<Int>(path: "a", noContentResponse: { 0 })) == 0)
        _ = try await client.send(Endpoint<EmptyResponse>(path: "b"))
        await #expect(throws: NetworkError.decoding) { try await client.send(Endpoint<Bool>(path: "c")) }
        await #expect(throws: NetworkError.invalidRequest) {
            try await client.send(Endpoint<Bool>(path: "https://example.net"))
        }
    }
}
