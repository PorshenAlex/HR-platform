import Foundation

/// Преобразует «сырой» неуспешный HTTP-ответ в доменно-специфичную ошибку сервиса.
///
/// Если маппер вернул `nil`, клиент бросит штатный `NetworkError`
/// (401 → .unauthorized, 404 → .notFound, остальные → .server).
public protocol ErrorPayloadMapper: Sendable {

    func mapError(statusCode: Int, data: Data) -> Error?
}
