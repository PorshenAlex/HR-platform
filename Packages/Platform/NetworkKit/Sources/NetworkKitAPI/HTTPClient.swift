import Foundation

/// Минимальная транспортная абстракция над `URLSession.data(for:)`.
///
/// Контракт фокусируется на `HTTPURLResponse`: реализации обязаны вернуть
/// именно его, иначе вызывающий код вправе считать ситуацию транспортной ошибкой.
public protocol HTTPClient: Sendable {

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}
