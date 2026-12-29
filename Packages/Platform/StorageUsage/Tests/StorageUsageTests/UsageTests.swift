import StorageUsageAPI
import StorageUsageImpl
import Testing

private actor Cache {
    var bytes = 16
    func clear() { bytes = 0 }
}

@Test func onlyRegisteredCachesCanBeCleared() async throws {
    let cache = Cache()
    let service = StorageUsageService([
        .init(id: "cache", title: "Cache", measure: { await cache.bytes }, clear: { await cache.clear() }),
        .init(id: "read", title: "Protected", measure: { throw StorageUsageError.busy })
    ])
    let before = await service.snapshot()
    #expect(before.map { $0.bytes } == [16, nil])
    #expect(before.map { $0.canClear } == [true, false])
    for id in ["read", "missing"] {
        await #expect(throws: StorageUsageError.notClearable) { try await service.clear(id: id) }
    }
    try await service.clear(id: "cache")
    #expect(await service.snapshot().first?.bytes == 0)
}
