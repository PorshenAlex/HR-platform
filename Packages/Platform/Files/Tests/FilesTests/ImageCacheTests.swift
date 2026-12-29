import FilesAPI
import FilesImpl
import Testing
import UIKit

private actor Counter {
    var count = 0
    func record() { count += 1 }
}

@MainActor
struct ImageCacheTests {
    private var png: Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: 100, height: 50)
        return UIGraphicsImageRenderer(size: size, format: format).pngData { context in
            UIColor.blue.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }
    private let small = ImageRequest(id: "a", maxPixelSize: 20)

    @Test func concurrentLoadsShareWorkAndDifferentSizesHaveSeparateKeys() async throws {
        let count = Counter()
        let cache = InMemoryImageCache { [png] _ in
            await count.record()
            try await Task.sleep(for: .milliseconds(10))
            return png
        }
        async let first = cache.image(for: small)
        async let second = cache.image(for: small)
        let (a, b) = try await (first, second)
        #expect(a === b)
        #expect(a.cgImage?.width == 20)
        #expect(a.cgImage?.height == 10)
        #expect(await count.count == 1)
        #expect(cache.cachedImage(for: small) === a)
        let large = try await cache.image(for: .init(id: "a", maxPixelSize: 80))
        #expect(large.cgImage?.width == 80)
        #expect(await count.count == 2)
        cache.clear()
        #expect(cache.totalBytes == 0)
    }

    @Test func leastRecentlyUsedEviction() async throws {
        let data = png
        let image = try #require(ImageDownsampling.decodeImage(data: data, maxPixelSize: 20)?.cgImage)
        let budget = 2 * image.bytesPerRow * image.height
        let cache = InMemoryImageCache(byteLimit: budget) { _ in data }
        let b = ImageRequest(id: "b", maxPixelSize: 20)
        let c = ImageRequest(id: "c", maxPixelSize: 20)
        _ = try await cache.image(for: small)
        _ = try await cache.image(for: b)
        _ = cache.cachedImage(for: small)
        _ = try await cache.image(for: c)
        #expect(cache.cachedImage(for: b) == nil)
        #expect(cache.cachedImage(for: small) != nil)
        #expect(cache.totalBytes <= budget)
    }

    @Test func clearingDuringLoadPreventsRepopulation() async {
        let (started, signal) = AsyncStream<Void>.makeStream()
        let cache = InMemoryImageCache { [png] _ in
            signal.yield()
            try await Task.sleep(for: .seconds(3))
            return png
        }
        let load = Task { try await cache.image(for: small) }
        var iterator = started.makeAsyncIterator()
        await iterator.next()
        cache.clear()
        do {
            _ = try await load.value
            Issue.record("A cleared load should be cancelled")
        } catch { #expect(error is CancellationError) }
        #expect(cache.totalBytes == 0)
    }

    @Test func failedLoadsAreNotCached() async {
        let cache = InMemoryImageCache(inputLimit: 1) { _ in Data([1, 2]) }
        do {
            _ = try await cache.image(for: small)
            Issue.record("Unexpected image")
        } catch { #expect(error as? ImageLoadingError == .oversized) }
        #expect(cache.totalBytes == 0)
        #expect(ImageDownsampling.decodeImage(data: Data(), maxPixelSize: 10) == nil)
    }
}
