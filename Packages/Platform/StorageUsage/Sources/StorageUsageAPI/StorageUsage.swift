public struct StorageContributor: Sendable {
    public let id: String
    public let title: String
    public let measure: @Sendable () async throws -> Int
    public let clear: (@Sendable () async throws -> Void)?

    public init(
        id: String, title: String,
        measure: @escaping @Sendable () async throws -> Int,
        clear: (@Sendable () async throws -> Void)? = nil
    ) {
        self.id = id
        self.title = title
        self.measure = measure
        self.clear = clear
    }
}

public struct StorageItem: Sendable, Identifiable, Equatable {
    public let id: String
    public let title: String
    public let bytes: Int?
    public let canClear: Bool

    public init(id: String, title: String, bytes: Int?, canClear: Bool) {
        self.id = id
        self.title = title
        self.bytes = bytes
        self.canClear = canClear
    }
}

public enum StorageUsageError: Error { case notClearable, busy }

public protocol StorageReporting: Sendable {
    func snapshot() async -> [StorageItem]
    func clear(id: String) async throws
}
