import Foundation
import FoundationKitAPI
import NetworkKitAPI

/// Retries reads only. Callers remain responsible for authentication and writes.
public struct RetryingAPIClient: APIClient {
    private let wrapped: any APIClient
    private let policy: RetryPolicy
    private let sleeper: any RetrySleeper

    public init(
        wrapping client: any APIClient,
        policy: RetryPolicy = .standard,
        sleeper: any RetrySleeper = SystemRetrySleeper()
    ) {
        wrapped = client
        self.policy = policy
        self.sleeper = sleeper
    }

    public func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        guard endpoint.method == .get else { return try await wrapped.send(endpoint) }
        return try await withRetry(policy: policy, sleeper: sleeper, classify: Self.classify) { _ in
            try await wrapped.send(endpoint)
        }
    }

    private static func classify(_ error: Error) -> RetryDecision {
        guard let network = error as? NetworkError else { return .stop }
        switch network {
        case .server(let status, let delay) where [429, 500, 502, 503, 504].contains(status):
            guard let delay else { return .retry }
            guard delay.isFinite, (0...86_400).contains(delay) else { return .stop }
            return .retry(after: .seconds(delay))
        case .transport(.timedOut), .transport(.networkConnectionLost), .transport(.cannotConnectToHost):
            return .retry
        default:
            return .stop
        }
    }
}
