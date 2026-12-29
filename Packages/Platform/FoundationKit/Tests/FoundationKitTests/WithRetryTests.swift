import Foundation
import Testing
import FoundationKitAPI

@Suite("withRetry")
struct WithRetryTests {

    private struct DomainError: Error, Equatable {
        let code: Int
    }

    // MARK: - Success paths

    @Test("succeeds on the 2nd attempt after one retryable failure")
    func succeedsOnSecondAttempt() async throws {
        let calls = Counter()
        let sleeper = RecordingRetrySleeper()
        let policy = RetryPolicy(maxAttempts: 5, delay: 1, backoffStrategy: .constant)

        let result = try await withRetry(
            policy: policy,
            sleeper: sleeper,
            jitterFactor: { 0 },
            classify: { _ in .retry },
            operation: { attempt in
                let n = calls.increment()
                guard n >= 2 else { throw DomainError(code: 1) }
                return "ok-\(attempt)"
            }
        )

        #expect(result == "ok-2")
        #expect(calls.count == 2)
        #expect(sleeper.recorded.count == 1)
        #expect(sleeper.recorded == [.seconds(1)])
    }

    @Test("succeeds on the 3rd attempt after two retryable failures")
    func succeedsOnThirdAttempt() async throws {
        let calls = Counter()
        let sleeper = RecordingRetrySleeper()
        let policy = RetryPolicy(maxAttempts: 5, delay: 1, backoffStrategy: .constant)

        let result = try await withRetry(
            policy: policy,
            sleeper: sleeper,
            jitterFactor: { 0 },
            classify: { _ in .retry },
            operation: { attempt in
                let n = calls.increment()
                guard n >= 3 else { throw DomainError(code: 1) }
                return attempt
            }
        )

        #expect(result == 3)
        #expect(calls.count == 3)
        #expect(sleeper.recorded.count == 2)
    }

    // MARK: - .stop

    @Test("classify .stop propagates the original error after a single attempt")
    func classifyStopStopsImmediately() async {
        let calls = Counter()
        let sleeper = RecordingRetrySleeper()
        let policy = RetryPolicy(maxAttempts: 5, delay: 1, backoffStrategy: .constant)

        await #expect(throws: DomainError(code: 42)) {
            try await withRetry(
                policy: policy,
                sleeper: sleeper,
                classify: { _ in .stop },
                operation: { _ in
                    calls.increment()
                    throw DomainError(code: 42)
                }
            )
        }

        #expect(calls.count == 1)
        #expect(sleeper.recorded.isEmpty)
    }

    // MARK: - maxTotalDuration gate

    @Test("maxTotalDuration stops retries before maxAttempts is exhausted")
    func maxTotalDurationCutsRetriesShort() async {
        let calls = Counter()
        let sleeper = RecordingRetrySleeper()
        // Constant 3s delay, cap 5s: 1-й ретрай проходит (0+3<=5), 2-й уже не помещается (3+3>5).
        let policy = RetryPolicy(
            maxAttempts: 5,
            delay: 3,
            backoffStrategy: .constant,
            maxTotalDuration: .seconds(5)
        )

        await #expect(throws: DomainError(code: 7)) {
            try await withRetry(
                policy: policy,
                sleeper: sleeper,
                jitterFactor: { 0 },
                classify: { _ in .retry },
                operation: { _ in
                    calls.increment()
                    throw DomainError(code: 7)
                }
            )
        }

        // Отработали 2 попытки (1-я + 1 ретрай), 3-я не состоялась — бюджет исчерпан
        // до пятой (maxAttempts) попытки.
        #expect(calls.count == 2)
        #expect(sleeper.recorded.count == 1)
        #expect(sleeper.recorded == [.seconds(3)])
    }

    // MARK: - explicit retry(after:) overrides backoff

    @Test("explicit retry(after:) takes priority over the policy backoff")
    func explicitRetryAfterOverridesBackoff() async throws {
        let sleeper = RecordingRetrySleeper()
        // Огромный экспоненциальный бэкофф — если бы он использовался, тест бы не прошёл
        // по значению задержки.
        let policy = RetryPolicy(maxAttempts: 3, delay: 100, backoffStrategy: .exponential(base: 100))

        let result = try await withRetry(
            policy: policy,
            sleeper: sleeper,
            classify: { _ in .retry(after: .seconds(42)) },
            operation: { attempt in
                guard attempt > 1 else { throw DomainError(code: 1) }
                return "done"
            }
        )

        #expect(result == "done")
        #expect(sleeper.recorded == [.seconds(42)])
    }

    // MARK: - CancellationError

    @Test("CancellationError from the operation rethrows instantly without retry or sleep")
    func cancellationErrorRethrowsInstantly() async {
        let calls = Counter()
        let sleeper = RecordingRetrySleeper()
        let policy = RetryPolicy(maxAttempts: 5, delay: 1, backoffStrategy: .constant)

        await #expect(throws: CancellationError.self) {
            try await withRetry(
                policy: policy,
                sleeper: sleeper,
                classify: { _ in
                    Issue.record("classify must not be consulted for CancellationError")
                    return .stop
                },
                operation: { _ in
                    calls.increment()
                    throw CancellationError()
                }
            )
        }

        #expect(calls.count == 1)
        #expect(sleeper.recorded.isEmpty)
    }

    // MARK: - onRetry hook

    @Test("onRetry is invoked with the failed attempt number, chosen delay and error")
    func onRetryReceivesAttemptDelayAndError() async throws {
        let sleeper = RecordingRetrySleeper()
        let policy = RetryPolicy(maxAttempts: 5, delay: 2, backoffStrategy: .constant)
        let observed = ObservedRetries()

        _ = try await withRetry(
            policy: policy,
            sleeper: sleeper,
            jitterFactor: { 0 },
            onRetry: { attempt, delay, error in
                observed.append((attempt: attempt, delay: delay, error: error as? DomainError))
            },
            classify: { _ in .retry },
            operation: { attempt in
                guard attempt > 2 else { throw DomainError(code: attempt) }
                return "ok"
            }
        )

        let entries = observed.entries
        #expect(entries.count == 2)
        #expect(entries[0].attempt == 1)
        #expect(entries[0].delay == .seconds(2))
        #expect(entries[0].error == DomainError(code: 1))
        #expect(entries[1].attempt == 2)
        #expect(entries[1].delay == .seconds(2))
        #expect(entries[1].error == DomainError(code: 2))
    }

    // MARK: - Last attempt never retries

    @Test("maxAttempts == 1 never retries even when classify says .retry")
    func singleAttemptPolicyNeverRetries() async {
        let calls = Counter()
        let sleeper = RecordingRetrySleeper()
        let policy = RetryPolicy(maxAttempts: 1, delay: 1, backoffStrategy: .constant)

        await #expect(throws: DomainError(code: 9)) {
            try await withRetry(
                policy: policy,
                sleeper: sleeper,
                classify: { _ in .retry },
                operation: { _ in
                    calls.increment()
                    throw DomainError(code: 9)
                }
            )
        }

        #expect(calls.count == 1)
        #expect(sleeper.recorded.isEmpty)
    }

    // MARK: - Helpers

    /// Простой потокобезопасный счётчик вызовов.
    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0

        @discardableResult
        func increment() -> Int {
            lock.lock(); defer { lock.unlock() }
            value += 1
            return value
        }

        var count: Int {
            lock.lock(); defer { lock.unlock() }
            return value
        }
    }

    /// Потокобезопасный журнал вызовов `onRetry`.
    private final class ObservedRetries: @unchecked Sendable {
        private let lock = NSLock()
        private var storage: [(attempt: Int, delay: Duration, error: DomainError?)] = []

        func append(_ entry: (attempt: Int, delay: Duration, error: DomainError?)) {
            lock.lock(); defer { lock.unlock() }
            storage.append(entry)
        }

        var entries: [(attempt: Int, delay: Duration, error: DomainError?)] {
            lock.lock(); defer { lock.unlock() }
            return storage
        }
    }
}
