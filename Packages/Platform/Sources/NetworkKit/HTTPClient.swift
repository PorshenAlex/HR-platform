import Foundation

public protocol HTTPClient: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
    func invalidate()
}

public protocol ClientIdentity: Sendable {
    func credential(for challenge: URLAuthenticationChallenge) async -> URLCredential?
    func prepareRedirect(_ request: URLRequest) async throws -> URLRequest
}

public struct HostPolicy: Sendable {
    public let apiHost: String
    private let identityHosts: Set<String>

    public init(apiHost: String, identityHosts: Set<String>) {
        self.apiHost = apiHost.lowercased()
        self.identityHosts = Set(identityHosts.map { $0.lowercased() })
    }

    public func allows(_ url: URL?) -> Bool {
        guard let url, url.scheme == "https", let host = url.host?.lowercased(),
              url.user == nil, url.password == nil, url.port == nil || url.port == 443
        else { return false }
        return allows(host: host)
    }

    func allows(host: String) -> Bool {
        host == apiHost || identityHosts.contains(host)
    }
}

/// One ephemeral cookie jar per login. Only this instance owns its session.
public final class SessionClient: HTTPClient {
    private let policy: HostPolicy
    private let session: URLSession

    public init(policy: HostPolicy, identity: any ClientIdentity) {
        self.policy = policy
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 45
        session = URLSession(configuration: config,
                             delegate: SessionDelegate(policy: policy, identity: identity),
                             delegateQueue: nil)
    }

    public func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        guard policy.allows(request.url), request.url?.host == policy.apiHost
        else { throw URLError(.badURL) }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.url?.host == policy.apiHost
        else { throw URLError(.badServerResponse) }
        return (data, http)
    }

    public func invalidate() {
        session.invalidateAndCancel()
    }

    deinit { invalidate() }
}

private final class SessionDelegate: NSObject, URLSessionTaskDelegate {
    let policy: HostPolicy
    let identity: any ClientIdentity

    init(policy: HostPolicy, identity: any ClientIdentity) {
        self.policy = policy
        self.identity = identity
    }

    func urlSession(
        _ session: URLSession, didReceive challenge: URLAuthenticationChallenge
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        let space = challenge.protectionSpace
        guard space.authenticationMethod == NSURLAuthenticationMethodClientCertificate
        else { return (.performDefaultHandling, nil) }
        guard policy.allows(host: space.host.lowercased()), space.port == 443,
              challenge.previousFailureCount == 0,
              let credential = await identity.credential(for: challenge)
        else { return (.cancelAuthenticationChallenge, nil) }
        return (.useCredential, credential)
    }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest
    ) async -> URLRequest? {
        guard policy.allows(request.url) else { return nil }
        var redirected = request
        if request.url?.host != response.url?.host {
            for field in ["Authorization", "Cookie", "x-hrp-application-client"] {
                redirected.setValue(nil, forHTTPHeaderField: field)
            }
        }
        guard let prepared = try? await identity.prepareRedirect(redirected),
              policy.allows(prepared.url) else { return nil }
        return prepared
    }
}
