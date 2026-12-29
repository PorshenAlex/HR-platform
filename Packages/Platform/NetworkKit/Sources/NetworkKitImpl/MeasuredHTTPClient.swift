import Foundation
import NetworkKitAPI

public struct MeasuredHTTPClient: HTTPClient {
    private let base: any HTTPClient
    private let record: @Sendable (TransportMetric) async -> Void

    public init(_ base: any HTTPClient, record: @escaping @Sendable (TransportMetric) async -> Void) {
        self.base = base
        self.record = record
    }

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let method = request.httpMethod.flatMap(HTTPMethod.init(rawValue:))
        let start = ContinuousClock.now
        do {
            let (data, response) = try await base.data(for: request)
            await record(.init(method: method, outcome: .response(response.statusCode),
                               elapsed: start.duration(to: .now), receivedBytes: data.count))
            return (data, response)
        } catch {
            let cancelled = error is CancellationError || (error as? URLError)?.code == .cancelled
            await record(.init(method: method, outcome: cancelled ? .cancelled : .failed,
                               elapsed: start.duration(to: .now), receivedBytes: 0))
            throw error
        }
    }
}
