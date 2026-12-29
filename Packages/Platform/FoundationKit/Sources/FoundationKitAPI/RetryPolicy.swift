import Foundation

// MARK: - RetryPolicy

/// Политика повторных попыток выполнения задачи.
public struct RetryPolicy: Sendable {
    public let maxAttempts: Int
    public let delay: TimeInterval
    public let backoffStrategy: BackoffStrategy
    /// Доля джиттера (0 = выключен). Итоговая задержка домножается на
    /// `(1 + jitter * factor)`, где `factor ∈ [-1, 1]` (см. `backoffDuration(after:jitterFactor:)`).
    /// Например, `jitter = 0.2` → случайный разброс задержки ±20 %.
    public let jitter: Double
    /// Верхняя граница суммарного времени всех задержек между попытками.
    /// `nil` — без ограничения. Как только «накопленное + следующая задержка»
    /// превышает потолок, ретраи прекращаются (см. `withRetry`).
    public let maxTotalDuration: Duration?

    public init(
        maxAttempts: Int,
        delay: TimeInterval,
        backoffStrategy: BackoffStrategy = .constant,
        jitter: Double = 0,
        maxTotalDuration: Duration? = nil
    ) {
        self.maxAttempts = maxAttempts
        self.delay = delay
        self.backoffStrategy = backoffStrategy
        self.jitter = jitter
        self.maxTotalDuration = maxTotalDuration
    }

    // MARK: - Backoff

    /// Базовая задержка перед попыткой `attempt` (1-based) без джиттера.
    public func backoffDuration(after attempt: Int) -> Duration {
        backoffDuration(after: attempt, jitterFactor: { 0 })
    }

    /// Задержка с инъектируемым джиттером.
    ///
    /// - Parameter jitterFactor: источник джиттера, возвращает `Double ∈ [-1, 1]`.
    ///   Итоговая задержка = базовая `* (1 + jitter * factor)`, но не меньше нуля.
    ///   При `jitter == 0` значение `jitterFactor` игнорируется.
    public func backoffDuration(after attempt: Int, jitterFactor: () -> Double) -> Duration {
        let attempt = max(1, attempt)
        let seconds: TimeInterval = switch backoffStrategy {
        case .constant:
            delay
        case .linear(let step):
            delay + step * TimeInterval(attempt - 1)
        case .exponential(let base, let multiplier):
            base * pow(multiplier, TimeInterval(attempt - 1))
        case .quadratic(let base):
            base * pow(Double(attempt), 2)
        }
        let factor = jitter > 0 ? max(-1, min(1, jitterFactor())) : 0
        let adjusted = max(0, seconds) * max(0, 1 + jitter * factor)
        guard adjusted.isFinite, adjusted < Double(Int64.max) else { return .seconds(Int64.max) }
        return .seconds(adjusted)
    }

    /// Возвращает копию политики с переопределённым `maxTotalDuration`.
    public func withMaxTotalDuration(_ duration: Duration?) -> RetryPolicy {
        RetryPolicy(
            maxAttempts: maxAttempts,
            delay: delay,
            backoffStrategy: backoffStrategy,
            jitter: jitter,
            maxTotalDuration: duration
        )
    }
}

// MARK: - BackoffStrategy

extension RetryPolicy {
    public enum BackoffStrategy: Sendable {
        case constant
        case linear(step: TimeInterval)
        case exponential(base: TimeInterval, multiplier: Double = 2.0)
        /// Квадратичный рост: `base * attempt^2` (attempt — 1-based).
        case quadratic(base: TimeInterval)
    }
}

// MARK: - Presets

extension RetryPolicy {

    /// Без ретраев — ровно одна попытка.
    public static let none = RetryPolicy(
        maxAttempts: 1,
        delay: 0,
        backoffStrategy: .constant,
        jitter: 0,
        maxTotalDuration: nil
    )

    /// По умолчанию — 3 попытки, старт ~0.5 s,
    /// экспоненциальный рост ×2, джиттер ±20 %, суммарный бюджет ~8 s.
    public static let standard = RetryPolicy(
        maxAttempts: 3,
        delay: 0.5,
        backoffStrategy: .exponential(base: 0.5, multiplier: 2.0),
        jitter: 0.2,
        maxTotalDuration: .seconds(8)
    )
}
