import Foundation
import NetworkKitAPI

/// Адаптер, выставляющий значение произвольного HTTP-заголовка.
///
/// Значение запрашивается лениво на каждый запрос — это позволяет
/// поставлять динамически меняющиеся данные (например, текущий userId).
public struct StaticHeaderAdapter: RequestAdapter {

    public typealias ValueProvider = @Sendable () -> String

    private let header: String
    private let valueProvider: ValueProvider

    public init(header: String, value: @escaping ValueProvider) {
        self.header = header
        self.valueProvider = value
    }

    public init(header: String, value: String) {
        self.header = header
        self.valueProvider = { value }
    }

    public func adapt(_ request: URLRequest) async throws -> URLRequest {
        var mutable = request
        mutable.setValue(valueProvider(), forHTTPHeaderField: header)
        return mutable
    }
}
