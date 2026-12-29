import Foundation
import Observation

public struct DeepLink: Sendable, Equatable {
    public let scheme: String
    public let host: String
    public let path: [String]
    public let parameters: [String: String]

    public init?(_ url: URL) {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let scheme = parts.scheme, let host = parts.host, !host.isEmpty,
              parts.user == nil, parts.password == nil, parts.port == nil,
              parts.fragment == nil else { return nil }
        self.scheme = scheme.lowercased()
        self.host = host.lowercased()
        var path: [String] = []
        if !parts.percentEncodedPath.isEmpty && parts.percentEncodedPath != "/" {
            guard parts.percentEncodedPath.hasPrefix("/") else { return nil }
            for item in parts.percentEncodedPath.dropFirst().split(separator: "/", omittingEmptySubsequences: false) {
                guard let value = item.removingPercentEncoding, !value.isEmpty,
                      value != ".", value != "..", !value.contains("/"), !value.contains("\\"),
                      value.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
                path.append(value)
            }
        }
        self.path = path
        var query: [String: String] = [:]
        for item in parts.queryItems ?? [] {
            guard !item.name.isEmpty, query[item.name] == nil, let value = item.value else { return nil }
            query[item.name] = value
        }
        parameters = query
    }
}

@MainActor
public protocol Routing<Route>: AnyObject, Observable {
    associatedtype Route: Hashable & Sendable
    var path: [Route] { get set }
    func push(_ route: Route)
    func pop()
    func reset()
    @discardableResult func open(_ url: URL) -> Bool
}
