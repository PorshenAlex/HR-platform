import Foundation

/// `X-Request-Id` — случайный идентификатор HTTP-запроса, по которому на сервере
/// восстанавливается сквозная история вызова.
///
/// Идентификатор может проставить сам вызывающий код (через
/// `Endpoint.additionalHeaders`) — тогда его собственные логи склеиваются с логами
/// транспорта по одному и тому же значению. Если этого не сделать, заголовок
/// выставит `RequestIDAdapter` на стороне клиента.
public enum RequestID {

    public static let header = "X-Request-Id"

    /// Новый идентификатор запроса.
    public static func make() -> String {
        UUID().uuidString.lowercased()
    }
}
