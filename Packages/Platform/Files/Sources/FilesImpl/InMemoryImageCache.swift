import FilesAPI
import UIKit

/// Create one cache per session. Fetch and ImageIO run outside the main actor.
@MainActor
public final class InMemoryImageCache: ImageLoading {
    public typealias Loader = @Sendable (ImageRequest) async throws -> Data

    private struct Entry {
        let image: UIImage
        let bytes: Int
        var access: UInt64
    }

    private struct Job {
        let id = UUID()
        let task: Task<UIImage, Error>
    }

    private let disk: (any ImageDiskCaching)?
    private let loader: Loader
    private let byteLimit: Int
    private let inputLimit: Int
    private var entries: [ImageRequest: Entry] = [:]
    private var jobs: [ImageRequest: Job] = [:]
    private var tick: UInt64 = 0
    private var warnings: Task<Void, Never>?
    public private(set) var totalBytes = 0

    public init(
        byteLimit: Int = 16 * 1_024 * 1_024, inputLimit: Int = 10 * 1_024 * 1_024,
        disk: (any ImageDiskCaching)? = nil, loader: @escaping Loader
    ) {
        self.disk = disk
        self.byteLimit = max(0, byteLimit)
        self.inputLimit = max(0, inputLimit)
        self.loader = loader
        let events = NotificationCenter.default.notifications(named: UIApplication.didReceiveMemoryWarningNotification)
        warnings = Task { [weak self] in
            for await _ in events.map({ _ in () }) { self?.clear() }
        }
    }

    deinit {
        warnings?.cancel()
        for job in jobs.values { job.task.cancel() }
    }

    public func cachedImage(for request: ImageRequest) -> UIImage? {
        guard let image = entries[request]?.image else { return nil }
        tick &+= 1
        entries[request]?.access = tick
        return image
    }

    public func image(for request: ImageRequest) async throws -> UIImage {
        try Task.checkCancellation()
        guard !request.id.isEmpty, (1...4096).contains(request.maxPixelSize) else {
            throw ImageLoadingError.invalidRequest
        }
        if let image = cachedImage(for: request) { return image }
        let job: Job
        if let existing = jobs[request] {
            job = existing
        } else {
            job = Job(task: Task.detached(priority: .userInitiated) { [loader, inputLimit, disk] in
                try Task.checkCancellation()
                if let disk, let bytes = try? await disk.data(for: request, limit: inputLimit),
                   let image = ImageDownsampling.decodeImage(data: bytes, maxPixelSize: request.maxPixelSize) {
                    return image
                }
                try Task.checkCancellation()
                let data = try await loader(request)
                try Task.checkCancellation()
                guard data.count <= inputLimit else { throw ImageLoadingError.oversized }
                guard let image = ImageDownsampling.decodeImage(data: data, maxPixelSize: request.maxPixelSize)
                else { throw ImageLoadingError.decoding }
                try Task.checkCancellation()
                try? await disk?.store(data, for: request)
                return image
            })
            jobs[request] = job
        }

        let result = await job.task.result
        // A cleared job may finish after a new request for exactly the same key.
        guard !job.task.isCancelled else { throw CancellationError() }
        if jobs[request]?.id == job.id {
            jobs.removeValue(forKey: request)
            if case .success(let image) = result { store(image, for: request) }
        }
        try Task.checkCancellation()
        return try result.get()
    }

    public func clear() {
        for job in jobs.values { job.task.cancel() }
        jobs.removeAll()
        entries.removeAll()
        totalBytes = 0
    }

    public func clearAll() async throws {
        clear()
        try await disk?.clear()
    }

    private func store(_ image: UIImage, for request: ImageRequest) {
        guard let bitmap = image.cgImage else { return }
        let cost = bitmap.bytesPerRow * bitmap.height
        guard cost <= byteLimit else { return }
        while totalBytes > byteLimit - cost,
              let oldest = entries.min(by: { $0.value.access < $1.value.access }) {
            totalBytes -= oldest.value.bytes
            entries.removeValue(forKey: oldest.key)
        }
        tick &+= 1
        entries[request] = Entry(image: image, bytes: cost, access: tick)
        totalBytes += cost
    }
}
