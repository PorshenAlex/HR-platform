import Foundation
import NetworkKitAPI
import NetworkKitImpl
import NetworkKitTestKit
import Testing

@MainActor @Test func reachabilityRecoversAndFinishes() async {
    let (stream, sink) = AsyncStream<NetworkPath>.makeStream()
    let monitor = NetworkReachabilityMonitor(events: stream)
    var subscriber = monitor.updates.makeAsyncIterator()
    #expect(await subscriber.next()?.connection == .unknown)
    sink.yield(NetworkPath(.offline))
    #expect(await subscriber.next()?.online == false)
    sink.yield(NetworkPath(.wifi, constrained: true))
    #expect(await subscriber.next()?.constrained == true)
    #expect(monitor.current.online)
    monitor.stop()
    #expect(await subscriber.next() == nil)
}

@Test func transportIsMeasuredWithoutPayloads() async throws {
    let (metrics, sink) = AsyncStream<TransportMetric>.makeStream()
    let base = MockHTTPClient([.response(503, body: Data([1])), .failure(.cancelled), .failure(.timedOut)])
    let client = MeasuredHTTPClient(base) { sink.yield($0) }
    let request = URLRequest(url: URL(string: "https://example.org")!)
    _ = try await client.data(for: request)
    for _ in 0..<2 {
        await #expect(throws: URLError.self) { try await client.data(for: request) }
    }
    sink.finish()
    var iterator = metrics.makeAsyncIterator()
    let first = try #require(await iterator.next())
    #expect(first.receivedBytes == 1 && first.outcome == .response(503))
    #expect(first.elapsed >= .zero)
    #expect(await iterator.next()?.outcome == .cancelled)
    #expect(await iterator.next()?.outcome == .failed)
    let fields = HeaderRedactor.safeFields([
        "AUTHORIZATION": "synthetic", "cookie": "x", "X-Custom": "y",
        "Accept": "application/json", "Content-Type": "text/plain; custom"
    ])
    #expect(fields == ["accept": "application/json", "content-type": "<redacted>"])
}
