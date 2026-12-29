import Foundation

// MARK: - RetryDecision

/// Решение классификатора: продолжать ретраить или остановиться.
public enum RetryDecision: Sendable {
    /// Прекратить ретраи и пробросить исходную ошибку.
    case stop
    /// Повторить. `after` — явная задержка; `nil` → взять из политики бэкоффа.
    case retry(after: Duration?)

    /// Повтор с задержкой из политики (сахар для `.retry(after: nil)`).
    public static var retry: RetryDecision { .retry(after: nil) }
}

// MARK: - withRetry

/// Универсальный retry-цикл поверх произвольной async-операции.
///
/// Инварианты:
/// - `CancellationError` пробрасывается мгновенно, без ретрая и без сна.
/// - `classify == .stop` → исходная ошибка пробрасывается.
/// - `.retry(after:)` → задержка = `explicit ?? policy.backoffDuration(after:jitterFactor:)`.
/// - При превышении `policy.maxTotalDuration` (накопленное + следующая задержка)
///   ретраи прекращаются, пробрасывается последняя ошибка.
/// - На последней попытке (`attempt == maxAttempts`) ретрая не происходит.
///
/// - Parameters:
///   - policy: политика (число попыток, бэкофф, джиттер, потолок времени).
///   - sleeper: как спать между попытками (по умолчанию реальный сон).
///   - jitterFactor: источник джиттера, `Double ∈ [-1, 1]` (по умолчанию случайный).
///   - onRetry: хук перед сном — номер только что упавшей попытки, выбранная
///     задержка и ошибка.
///   - classify: как трактовать ошибку.
///   - operation: операция; получает 1-based номер попытки.
public func withRetry<T: Sendable>(
    policy: RetryPolicy,
    sleeper: RetrySleeper = SystemRetrySleeper(),
    jitterFactor: @Sendable () -> Double = { Double.random(in: -1...1) },
    onRetry: (@Sendable (_ attempt: Int, _ delay: Duration, _ error: Error) -> Void)? = nil,
    classify: @Sendable (Error) -> RetryDecision,
    operation: @Sendable (_ attempt: Int) async throws -> T
) async throws -> T {
    let maxAttempts = max(1, policy.maxAttempts)
    var accumulated: Duration = .zero
    var attempt = 1

    while true {
        try Task.checkCancellation()
        do {
            return try await operation(attempt)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()

            // На последней попытке ретраить некуда.
            guard attempt < maxAttempts else { throw error }

            switch classify(error) {
            case .stop:
                throw error
            case .retry(let explicit):
                let delay = max(.zero, explicit ?? policy.backoffDuration(after: attempt, jitterFactor: jitterFactor))

                // Гейт по суммарному времени: следующая задержка выводит за потолок → стоп.
                if let cap = policy.maxTotalDuration, delay > cap - accumulated {
                    throw error
                }
                if policy.maxTotalDuration != nil { accumulated += delay }
                onRetry?(attempt, delay, error)
                try await sleeper.sleep(for: delay)
                attempt += 1
            }
        }
    }
}
