import StorageUsageAPI

public actor StorageUsageService: StorageReporting {
    private let contributors: [StorageContributor]
    private var clearing = Set<String>()

    public init(_ contributors: [StorageContributor]) {
        precondition(Set(contributors.map { $0.id }).count == contributors.count)
        precondition(contributors.allSatisfy { !$0.id.isEmpty })
        self.contributors = contributors
    }

    public func snapshot() async -> [StorageItem] {
        var items: [StorageItem] = []
        for source in contributors {
            guard !Task.isCancelled else { break }
            let size = try? await source.measure()
            items.append(StorageItem(id: source.id, title: source.title,
                                     bytes: size.flatMap { $0 < 0 ? nil : $0 },
                                     canClear: source.clear != nil))
        }
        return items
    }

    public func clear(id: String) async throws {
        try Task.checkCancellation()
        guard let clear = contributors.first(where: { $0.id == id })?.clear else {
            throw StorageUsageError.notClearable
        }
        guard clearing.insert(id).inserted else { throw StorageUsageError.busy }
        defer { clearing.remove(id) }
        try await clear()
    }
}
