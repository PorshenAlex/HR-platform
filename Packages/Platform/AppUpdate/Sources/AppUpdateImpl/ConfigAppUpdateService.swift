import AppUpdateAPI
import Foundation
import RemoteConfigAPI
import StorageKitAPI

@MainActor
public final class ConfigAppUpdateService: AppUpdateMonitoring {
    private struct Dismissal: Codable {
        let installed: String?
        let target: String?
        let date: Date
    }

    private let config: any ConfigReading
    private let key: String
    private let current: AppVersion?
    private let storage: (any ScopedPreferences)?
    private let storageKey: StorageKey<Dismissal>
    private let interval: TimeInterval
    private let now: @Sendable () -> Date
    private var dismissal: Dismissal?
    private var observer: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var sinks: [UUID: AsyncStream<AppUpdateRequirement>.Continuation] = [:]
    private var last: AppUpdateRequirement?
    private var closed = false

    public init(
        config: any ConfigReading, key: String, current: AppVersion? = .current(),
        storage: (any ScopedPreferences)? = nil, repeatAfter: TimeInterval = 86_400,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        precondition(repeatAfter.isFinite && repeatAfter >= 0)
        self.config = config
        self.key = key
        self.current = current
        self.storage = storage
        self.interval = repeatAfter
        self.now = now
        storageKey = StorageKey("soft.v1." + key)
        dismissal = try? storage?.read(storageKey)
    }

    private var policy: AppUpdateConfig? {
        try? config.decode(AppUpdateConfig.self, for: key)
    }

    private var raw: AppUpdateRequirement {
        AppUpdatePolicy.requirement(current: current, config: policy)
    }

    public var requirement: AppUpdateRequirement {
        let decision = raw
        if case let .soft(prompt) = decision, remaining(for: prompt) > 0 { return .none }
        return decision
    }

    public var availableUpdate: AppUpdatePrompt? {
        AppUpdatePolicy.availableUpdate(current: current, config: policy)
    }

    public func dismiss(_ prompt: AppUpdatePrompt) throws {
        guard raw == .soft(prompt) else { return }
        let record = Dismissal(installed: current?.rawValue, target: prompt.latestVersion?.rawValue, date: now())
        try storage?.write(record, for: storageKey)
        dismissal = record
        publish()
    }

    public var requirements: AsyncStream<AppUpdateRequirement> {
        let id = UUID()
        let (stream, sink) = AsyncStream<AppUpdateRequirement>.makeStream(bufferingPolicy: .bufferingNewest(1))
        guard !closed else { sink.finish(); return stream }
        sink.onTermination = { [weak self] _ in
            Task { @MainActor in self?.sinks[id] = nil }
        }
        sinks[id] = sink
        sink.yield(requirement)
        if observer == nil {
            last = requirement
            let snapshots = config.updates
            observer = Task { [weak self] in
                for await _ in snapshots { self?.publish() }
                self?.finish()
            }
            publish()
        }
        return stream
    }

    private func remaining(for prompt: AppUpdatePrompt) -> TimeInterval {
        guard let dismissal, dismissal.installed.flatMap(AppVersion.init) == current,
              dismissal.target.flatMap(AppVersion.init) == prompt.latestVersion else { return 0 }
        let elapsed = now().timeIntervalSince(dismissal.date)
        return elapsed >= 0 ? max(0, interval - elapsed) : 0
    }

    private func publish() {
        guard !closed else { return }
        timer?.cancel()
        let value = requirement
        if value != last {
            last = value
            for sink in sinks.values { sink.yield(value) }
        }
        if case let .soft(prompt) = raw, !sinks.isEmpty {
            let delay = remaining(for: prompt)
            guard delay > 0 else { return }
            timer = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                self?.publish()
            }
        }
    }

    private func finish() {
        closed = true
        timer?.cancel()
        sinks.values.forEach { $0.finish() }
        sinks.removeAll()
    }

    deinit {
        observer?.cancel()
        timer?.cancel()
        sinks.values.forEach { $0.finish() }
    }
}
