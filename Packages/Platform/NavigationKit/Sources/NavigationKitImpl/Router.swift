import Foundation
import NavigationKitAPI
import Observation

@MainActor @Observable
public final class Router<Route: Hashable & Sendable>: Routing {
    public typealias Handler = @MainActor (DeepLink) -> [Route]?
    public var path: [Route] = []
    @ObservationIgnored private var handlers: [String: [String: [Handler]]] = [:]

    public init() {}

    public func push(_ route: Route) { path.append(route) }
    public func pop() { _ = path.popLast() }
    public func reset() { path.removeAll() }

    public func register(scheme: String, host: String, handler: @escaping Handler) {
        handlers[scheme.lowercased(), default: [:]][host.lowercased(), default: []].append(handler)
    }

    @discardableResult
    public func open(_ url: URL) -> Bool {
        guard let link = DeepLink(url), let candidates = handlers[link.scheme]?[link.host] else { return false }
        for handler in candidates {
            if let routes = handler(link) {
                path = routes
                return true
            }
        }
        return false
    }
}
