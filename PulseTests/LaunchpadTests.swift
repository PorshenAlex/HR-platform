import AuthorizationAPI
import AuthorizationImpl
import Foundation
import NetworkKit
import SecurityKit
import Testing

private struct StubClient: HTTPClient {
    var status = 200
    var json: String
    var inspect: @Sendable (URLRequest) throws -> Void = { _ in }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        try inspect(request)
        let url = try #require(request.url)
        let response = try #require(HTTPURLResponse(url: url, statusCode: status,
                                                    httpVersion: nil, headerFields: nil))
        return (Data(json.utf8), response)
    }
    func invalidate() {}
}

struct LaunchpadTests {
    private let build = AppBuild(appID: "test&client", version: "1.2", build: "3")

    @Test func verifiesOnlyBasicUserAndEncodesRequest() async throws {
        let client = StubClient(json: """
        {"success":true,"data":{"availableContent":[],"user":[
          {"type":"P.BASIC.PHOTO","personUuid":"other","tenant":"other"},
          {"type":"P.BASIC","personUuid":"user","tenant":"tenant"}],
          "versionInfo":{"needUpdate":true,"force":false}}}
        """) { request in
            #expect(request.httpMethod == "GET")
            #expect(request.url?.absoluteString == "https://api.test/api-mobile/launchpad/api/v5/init?version=1.2&build=3&appid=test%26client")
            #expect(request.value(forHTTPHeaderField: "x-hrp-application-client") == "assertion")
            #expect(request.value(forHTTPHeaderField: "X-B3-TraceId")?.count == 32)
            #expect(request.value(forHTTPHeaderField: "X-B3-SpanId")?.count == 16)
            #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        }
        let verifier = LaunchpadVerifier(host: "api.test", build: build, client: client) { "assertion" }
        let session = try await verifier.verify()
        #expect(session == Session(personID: "user", tenant: "tenant"))
    }

    @Test(arguments: [
        (403, "{}", LoginFailure.accessDenied),
        (401, "{}", .accessDenied),
        (503, "{}", .unavailable),
        (200, "not json", .invalidResponse),
        (200, #"{"success":true,"data":{"user":[]}}"#, .invalidResponse),
        (200, #"{"success":true,"data":{"user":[{"type":"P.BASIC","personUuid":"a"}]}}"#, .invalidResponse),
        (200, #"{"success":false,"error":{"code":"NO_ACCESS_TO_PILOT"}}"#, .accessDenied),
        (200, #"{"success":true,"data":{"versionInfo":{"needUpdate":true,"force":true}}}"#, .updateRequired),
        (200, #"{"success":true,"data":{"authTokenInfo":{"impersonated":true}}}"#, .accessDenied)
    ])
    func rejects(status: Int, json: String, expected: LoginFailure) async {
        let client = StubClient(status: status, json: json)
        let verifier = LaunchpadVerifier(host: "api.test", build: build, client: client) { nil }
        await #expect(throws: expected) { try await verifier.verify() }
    }

    @Test func cannotSendWhenConfiguredSigningFails() async {
        let client = StubClient(json: "") { _ in Issue.record("Unexpected request") }
        let verifier = LaunchpadVerifier(host: "api.test", build: build, client: client) {
            try ClientAssertion(keyID: "test", keyTag: "").make(appID: "app", version: "1", build: "1")
        }
        await #expect(throws: LoginFailure.configuration) { try await verifier.verify() }
    }

    @Test func allowsOnlyHTTPSAndExplicitHosts() {
        let policy = HostPolicy(apiHost: "api.test", identityHosts: ["login.test"])
        #expect(policy.allows(URL(string: "https://login.test/auth")))
        #expect(policy.allows(URL(string: "https://api.test")))
        for url in ["http://api.test", "https://evil.api.test", "https://api.test:8000",
                    "https://login.test@evil.test/", "https://user@api.test", "https://evil.test"] {
            #expect(!policy.allows(URL(string: url)))
        }
    }

    @Test func reportsOffline() async {
        let client = StubClient(json: "") { _ in throw URLError(.notConnectedToInternet) }
        let verifier = LaunchpadVerifier(host: "api.test", build: build, client: client) { nil }
        await #expect(throws: LoginFailure.offline) { try await verifier.verify() }
    }
}
