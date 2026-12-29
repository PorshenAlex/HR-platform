import Foundation
import Observation
import RemoteConfigAPI
import StorageKitAPI

@MainActor @Observable
public final class RemoteConfig: RemoteConfigService, ConfigChangeReporting {
    public let schema: ConfigSchema
    public var defaults: ConfigValues { schema.defaults }
    @ObservationIgnored private var changes: [UUID: AsyncStream<Set<String>>.Continuation] = [:]
    public private(set) var values: ConfigValues
    public private(set) var remote: ConfigValues = [:]
    public private(set) var updatedAt: Date?
    #if DEBUG
    public private(set) var overrides: ConfigValues = [:]
    #endif

    private struct Cache: Codable {
        let values: ConfigValues
        let updatedAt: Date?
    }

    private let loader: ConfigLoader?
    private let storage: (any PreferencesStoring)?
    private let key: String
    private let maxAge: TimeInterval
    @ObservationIgnored private var refreshTask: Task<Bool, Never>?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored private var revision = UUID()
    @ObservationIgnored private var closed = false
    @ObservationIgnored private var streams: [UUID: AsyncStream<ConfigValues>.Continuation] = [:]

    public convenience init(
        defaults: ConfigValues,
        scope: String,
        storage: (any PreferencesStoring)? = nil,
        maxAge: TimeInterval = 86_400,
        loader: ConfigLoader? = nil
    ) {
        guard let schema = try? ConfigSchema(defaults: defaults) else {
            preconditionFailure("Invalid defaults")
        }
        self.init(schema: schema, scope: scope, storage: storage, maxAge: maxAge, loader: loader)
    }

    public init(
        schema: ConfigSchema,
        scope: String,
        storage: (any PreferencesStoring)? = nil,
        maxAge: TimeInterval = 86_400,
        loader: ConfigLoader? = nil
    ) {
        precondition(!scope.isEmpty && maxAge.isFinite && maxAge > 0)
        self.schema = schema
        self.values = schema.defaults
        self.storage = storage
        self.loader = loader
        self.maxAge = maxAge
        key = "config.v1.\(scope)"
        if let saved = storage?.value(Cache.self, forKey: key),
           let date = saved.updatedAt, (0..<maxAge).contains(Date().timeIntervalSince(date)) {
            remote = accepted(saved.values)
            updatedAt = date
            scheduleExpiry(from: date)
        }
        #if DEBUG
        overrides = accepted(storage?.value(ConfigValues.self, forKey: "debug." + key) ?? [:])
        #endif
        publish()
    }

    deinit {
        expiry?.cancel()
        refreshTask?.cancel()
        for stream in streams.values { stream.finish() }
        for sink in changes.values { sink.finish() }
    }

    /// Deltas only. Distinct from the coalesced snapshot stream.
    public var changedKeys: AsyncStream<Set<String>> {
        let id = UUID()
        let (stream, sink) = AsyncStream<Set<String>>.makeStream()
        guard !closed else { sink.finish(); return stream }
        sink.onTermination = { [weak self] _ in
            Task { @MainActor in self?.changes[id] = nil }
        }
        changes[id] = sink
        return stream
    }

    public var updates: AsyncStream<ConfigValues> {
        let id = UUID()
        let (stream, continuation) = AsyncStream<ConfigValues>.makeStream(bufferingPolicy: .bufferingNewest(1))
        guard !closed else { continuation.finish(); return stream }
        continuation.onTermination = { [weak self] _ in
            Task { @MainActor in self?.streams[id] = nil }
        }
        streams[id] = continuation
        continuation.yield(values)
        return stream
    }

    @discardableResult
    public func refresh(force: Bool = false) async -> Bool {
        guard !closed, let loader, !Task.isCancelled else { return false }
        if let refreshTask, !force { return await refreshTask.value }
        refreshTask?.cancel()
        let token = UUID()
        revision = token
        let task = Task { [weak self] in
            defer { if self?.revision == token { self?.refreshTask = nil } }
            guard let snapshot = try? await loader(), !Task.isCancelled,
                  let self, revision == token, !closed else { return false }
            remote = accepted(snapshot)
            let date = Date()
            updatedAt = date
            storage?.save(Cache(values: remote, updatedAt: date), forKey: key)
            scheduleExpiry(from: date)
            publish()
            return true
        }
        refreshTask = task
        return await task.value
    }

    public func invalidate() {
        guard !closed else { return }
        closed = true
        revision = UUID()
        refreshTask?.cancel()
        refreshTask = nil
        expiry?.cancel()
        remote = [:]
        updatedAt = nil
        storage?.save(Cache(values: [:], updatedAt: nil), forKey: key)
        #if DEBUG
        overrides = [:]
        storage?.save(overrides, forKey: "debug." + key)
        #endif
        publish()
        for stream in streams.values { stream.finish() }
        streams.removeAll()
        for sink in changes.values { sink.finish() }
        changes.removeAll()
    }

    private func scheduleExpiry(from date: Date) {
        expiry?.cancel()
        let delay = max(0, maxAge - Date().timeIntervalSince(date))
        expiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            guard let self, !Task.isCancelled, updatedAt == date else { return }
            remote = [:]
            updatedAt = nil
            publish()
        }
    }

    private func accepted(_ incoming: ConfigValues) -> ConfigValues {
        incoming.filter { schema.accepts($0.value, for: $0.key) }
    }

    private func publish() {
        var next = defaults.merging(remote) { _, new in new }
        #if DEBUG
        next.merge(overrides) { _, new in new }
        #endif
        next = schema.effectiveValues(next)
        guard next != values else { return }
        let changed = Set(next.keys.filter { next[$0] != values[$0] })
        values = next
        for sink in changes.values { sink.yield(changed) }
        for stream in streams.values { stream.yield(next) }
    }
}

#if DEBUG
extension RemoteConfig: ConfigEditing {
    @discardableResult
    public func apply(overrides: ConfigValues) -> Bool {
        guard !closed, accepted(overrides).count == overrides.count else { return false }
        self.overrides = overrides
        storage?.save(overrides, forKey: "debug." + key)
        publish()
        return true
    }
}
#endif
