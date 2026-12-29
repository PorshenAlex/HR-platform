import Foundation

// MARK: - RetrySleeper

/// Абстракция «уснуть на заданную длительность» между попытками ретрая.
///
/// Вынесена в протокол, чтобы тесты могли подменять реальный сон и не ждать
/// секунды бэкоффа. Реализация **обязана** бросать `CancellationError` при
/// отмене текущей задачи — иначе `withRetry`/декораторы потеряют контракт
/// «сон прерывается отменой».
public protocol RetrySleeper: Sendable {
    func sleep(for duration: Duration) async throws
}

// MARK: - SystemRetrySleeper

/// Боевая реализация поверх `Task.sleep(for:)`.
public struct SystemRetrySleeper: RetrySleeper {

    public init() {}

    public func sleep(for duration: Duration) async throws {
        try await Task.sleep(for: duration)
    }
}
