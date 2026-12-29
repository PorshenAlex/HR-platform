import FilesAPI
import FilesImpl
import Testing
import UIKit

struct DiskTests {
    let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
    let a = ImageRequest(id: "../../a", maxPixelSize: 10)
    let b = ImageRequest(id: "b", maxPixelSize: 10)
    let c = ImageRequest(id: "c", maxPixelSize: 10)

    @Test func isolationBudgetAndExpiry() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = ImageDiskCache(scope: "../a", directory: root, byteLimit: 4)
        let other = ImageDiskCache(scope: "a", directory: root)
        let bytes = Data([1, 2])
        try await cache.store(bytes, for: a)
        try await cache.store(bytes, for: b)
        #expect(try await cache.data(for: a, limit: 2) == bytes)
        try await cache.store(bytes, for: c)
        #expect(try await cache.usage() == 4)
        #expect(try await cache.data(for: b, limit: 2) == nil)
        #expect(try await other.data(for: a, limit: 2) == nil)
        try await other.store(bytes, for: a)
        try await cache.clear()
        #expect(try await other.usage() == 2)
        let future = ImageDiskCache(scope: "a", directory: root, ttl: 1, now: { Date.distantFuture })
        #expect(try await future.usage() == 0)
    }

    @MainActor @Test func corruptEntryIsReplacedAndReused() async throws {
        defer { try? FileManager.default.removeItem(at: root) }
        let cache = ImageDiskCache(scope: "s", directory: root)
        try await cache.store(Data([0]), for: a)
        let png = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).pngData { _ in }
        let first = InMemoryImageCache(disk: cache) { _ in png }
        _ = try await first.image(for: a)
        first.clear()
        let second = InMemoryImageCache(disk: cache) { _ in throw ImageLoadingError.invalidRequest }
        _ = try await second.image(for: a)
        try await second.clearAll()
        #expect(try await cache.usage() == 0)
        #expect(second.totalBytes == 0)
    }
}
