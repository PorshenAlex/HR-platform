import Foundation
import NetworkKitAPI

/// Адаптер, добавляющий заголовок `Authorization: Bearer <token>`.
///
/// Источник токена принимается замыканием — это позволяет не вводить
/// зависимость от конкретных модулей аутентификации.
public struct BearerTokenAdapter: RequestAdapter {

    public typealias TokenProvider = @Sendable () async throws -> String

    private let tokenProvider: TokenProvider

    public init(tokenProvider: @escaping TokenProvider) {
        self.tokenProvider = tokenProvider
    }

    public func adapt(_ request: URLRequest) async throws -> URLRequest {
        let token = try await tokenProvider()
        var mutable = request
        mutable.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return mutable
    }
}
