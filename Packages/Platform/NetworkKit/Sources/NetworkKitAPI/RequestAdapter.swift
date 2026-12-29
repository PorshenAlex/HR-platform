import Foundation

/// Расширяемая точка модификации `URLRequest` перед отправкой.
///
/// Типичные сценарии: добавление `Authorization: Bearer ...`, фиксированных
/// заголовков (`X-User-Id`, `User-Agent`), подписи запроса.
///
/// Адаптеры применяются клиентом по порядку: каждый получает результат
/// предыдущего, что позволяет компоновать независимые шаги.
public protocol RequestAdapter: Sendable {

    func adapt(_ request: URLRequest) async throws -> URLRequest
}
