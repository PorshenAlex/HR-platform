import Foundation
import FoundationKitAPI


/// Тестовая реализация: не спит, а записывает запрошенные длительности.
///
/// Перед записью проверяет `Task.checkCancellation()`, сохраняя контракт
/// «сон прерывается отменой» — тесты на отмену продолжают работать без реального
/// ожидания.
final class RecordingRetrySleeper: RetrySleeper, @unchecked Sendable {

    private let lock = NSLock()
    private var storage: [Duration] = []

    init() {}

    /// Все длительности, переданные в `sleep(for:)`, в порядке вызовов.
    var recorded: [Duration] {
        lock.withLock { storage }
    }

    func sleep(for duration: Duration) async throws {
        try Task.checkCancellation()
        lock.withLock { storage.append(duration) }
    }
}
