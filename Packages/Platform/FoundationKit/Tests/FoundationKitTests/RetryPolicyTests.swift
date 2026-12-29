import Foundation
import Testing
import FoundationKitAPI

@Suite("RetryPolicy")
struct RetryPolicyTests {

    // MARK: - backoffDuration: constant

    @Test("constant backoff: same delay on every attempt")
    func constantBackoff() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 2, backoffStrategy: .constant)

        #expect(policy.backoffDuration(after: 1) == .seconds(2))
        #expect(policy.backoffDuration(after: 2) == .seconds(2))
        #expect(policy.backoffDuration(after: 3) == .seconds(2))
    }

    // MARK: - backoffDuration: linear

    @Test("linear backoff: delay + step * (attempt - 1)")
    func linearBackoff() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 2, backoffStrategy: .linear(step: 1))

        #expect(policy.backoffDuration(after: 1) == .seconds(2))
        #expect(policy.backoffDuration(after: 2) == .seconds(3))
        #expect(policy.backoffDuration(after: 3) == .seconds(4))
    }

    // MARK: - backoffDuration: quadratic

    @Test("quadratic backoff: base * attempt^2")
    func quadraticBackoff() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 0, backoffStrategy: .quadratic(base: 0.5))

        #expect(policy.backoffDuration(after: 1) == .seconds(0.5))
        #expect(policy.backoffDuration(after: 2) == .seconds(2.0))
        #expect(policy.backoffDuration(after: 3) == .seconds(4.5))
    }

    // MARK: - backoffDuration: exponential

    @Test("exponential backoff: base * multiplier^(attempt - 1), default multiplier x2")
    func exponentialBackoffDefaultMultiplier() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 0, backoffStrategy: .exponential(base: 1))

        #expect(policy.backoffDuration(after: 1) == .seconds(1))
        #expect(policy.backoffDuration(after: 2) == .seconds(2))
        #expect(policy.backoffDuration(after: 3) == .seconds(4))
    }

    @Test("exponential backoff: custom multiplier")
    func exponentialBackoffCustomMultiplier() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 0, backoffStrategy: .exponential(base: 0.3, multiplier: 1.8))

        #expect(policy.backoffDuration(after: 1) == .seconds(0.3))
        // 0.3 * 1.8 == 0.54, 0.3 * 1.8^2 == 0.972 — сверяем с формулой напрямую,
        // чтобы не зависеть от плавающей точки литералов.
        #expect(policy.backoffDuration(after: 2) == .seconds(0.3 * 1.8))
        #expect(policy.backoffDuration(after: 3) == .seconds(0.3 * pow(1.8, 2)))
    }

    // MARK: - jitter

    @Test("jitterFactor 0 leaves delay unchanged even when jitter is configured")
    func jitterFactorZero() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 10, backoffStrategy: .constant, jitter: 0.5)

        #expect(policy.backoffDuration(after: 1, jitterFactor: { 0 }) == .seconds(10))
    }

    @Test("jitterFactor +1 scales delay by (1 + jitter)")
    func jitterFactorPositiveOne() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 10, backoffStrategy: .constant, jitter: 0.5)

        #expect(policy.backoffDuration(after: 1, jitterFactor: { 1 }) == .seconds(15))
    }

    @Test("jitterFactor -1 scales delay by (1 - jitter)")
    func jitterFactorNegativeOne() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 10, backoffStrategy: .constant, jitter: 0.5)

        #expect(policy.backoffDuration(after: 1, jitterFactor: { -1 }) == .seconds(5))
    }

    @Test("jitterFactor is clamped to [-1, 1] before applying")
    func jitterFactorClampedToRange() {
        let policy = RetryPolicy(maxAttempts: 5, delay: 10, backoffStrategy: .constant, jitter: 0.5)

        // Источник джиттера вернул значение за пределами контракта [-1, 1] —
        // должно свестись к тому же результату, что и предельное -1/+1.
        #expect(policy.backoffDuration(after: 1, jitterFactor: { -5 }) == .seconds(5))
        #expect(policy.backoffDuration(after: 1, jitterFactor: { 5 }) == .seconds(15))
    }

    @Test("resulting delay never goes negative even with large jitter")
    func jitterNeverNegative() {
        // jitter=2.0 (200%) при factor=-1 даёт множитель (1 - 2) = -1 → должен клампиться до 0.
        let policy = RetryPolicy(maxAttempts: 5, delay: 5, backoffStrategy: .constant, jitter: 2.0)

        #expect(policy.backoffDuration(after: 1, jitterFactor: { -1 }) == .zero)
    }

    @Test("default backoffDuration(after:) is deterministic — no jitter applied")
    func defaultBackoffDurationIsDeterministic() {
        // Без jitter (jitter == 0) сахар backoffDuration(after:) обязан совпадать с
        // backoffDuration(after:jitterFactor:) при любом источнике джиттера.
        let policy = RetryPolicy(maxAttempts: 5, delay: 3, backoffStrategy: .constant, jitter: 0)

        #expect(policy.backoffDuration(after: 1) == policy.backoffDuration(after: 1, jitterFactor: { 1 }))
    }

    // MARK: - Presets

    @Test(".none: single attempt, no delay, no cap")
    func presetNone() {
        let policy = RetryPolicy.none
        #expect(policy.maxAttempts == 1)
        #expect(policy.delay == 0)
        #expect(policy.jitter == 0)
        #expect(policy.maxTotalDuration == nil)
        guard case .constant = policy.backoffStrategy else {
            Issue.record("expected .constant, got \(policy.backoffStrategy)")
            return
        }
    }

    @Test(".standard: 3 attempts, exponential x2 from 0.5s, ±20% jitter, 8s cap")
    func presetStandard() {
        let policy = RetryPolicy.standard
        #expect(policy.maxAttempts == 3)
        #expect(policy.delay == 0.5)
        #expect(policy.jitter == 0.2)
        #expect(policy.maxTotalDuration == .seconds(8))
        guard case .exponential(let base, let multiplier) = policy.backoffStrategy else {
            Issue.record("expected .exponential, got \(policy.backoffStrategy)")
            return
        }
        #expect(base == 0.5)
        #expect(multiplier == 2.0)
    }

    // MARK: - withMaxTotalDuration

    @Test("withMaxTotalDuration overrides only the cap, keeps the rest of the preset")
    func withMaxTotalDurationOverridesOnlyCap() {
        let tightened = RetryPolicy.standard.withMaxTotalDuration(.seconds(6))

        #expect(tightened.maxTotalDuration == .seconds(6))
        #expect(tightened.maxAttempts == RetryPolicy.standard.maxAttempts)
        #expect(tightened.delay == RetryPolicy.standard.delay)
        #expect(tightened.jitter == RetryPolicy.standard.jitter)
    }

    @Test("withMaxTotalDuration(nil) removes the cap")
    func withMaxTotalDurationNilRemovesCap() {
        let uncapped = RetryPolicy.standard.withMaxTotalDuration(nil)
        #expect(uncapped.maxTotalDuration == nil)
    }
}
