import Foundation
import NetworkKitAPI

/// Адаптер, выставляющий `X-Request-Id` тем запросам, где его не проставил
/// вызывающий код.
///
/// Заголовок ставится только если он ещё не выставлен: если вызывающий код
/// сгенерировал id сам (через `Endpoint.additionalHeaders`), чтобы связать свои
/// логи с логами транспорта, адаптер его не перетирает.
///
/// Адаптер работает на каждый транспортный вызов, поэтому при ретраях в
/// `RetryingAPIClient` каждая попытка (у которой нет id от вызывающего кода)
/// получает свой идентификатор — на сервере они опознаются раздельно.
public struct RequestIDAdapter: RequestAdapter {

    public typealias IDProvider = @Sendable () -> String

    private let idProvider: IDProvider

    public init(id: @escaping IDProvider = { RequestID.make() }) {
        self.idProvider = id
    }

    public func adapt(_ request: URLRequest) async throws -> URLRequest {
        guard request.value(forHTTPHeaderField: RequestID.header) == nil else { return request }
        var mutable = request
        mutable.setValue(idProvider(), forHTTPHeaderField: RequestID.header)
        return mutable
    }
}
