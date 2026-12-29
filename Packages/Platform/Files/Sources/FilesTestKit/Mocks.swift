import UIKit
import FilesAPI

@MainActor
public final class MockImageLoader: ImageLoading {
    public private(set) var requests: [ImageRequest] = []
    private var images: [ImageRequest: UIImage] = [:]
    private var generation = UUID()
    private let load: @MainActor (ImageRequest) async throws -> UIImage

    public init(load: @escaping @MainActor (ImageRequest) async throws -> UIImage) {
        self.load = load
    }

    public func cachedImage(for request: ImageRequest) -> UIImage? { images[request] }

    public func image(for request: ImageRequest) async throws -> UIImage {
        try Task.checkCancellation()
        if let image = images[request] { return image }
        let token = generation
        requests.append(request)
        let image = try await load(request)
        try Task.checkCancellation()
        guard token == generation else { throw CancellationError() }
        images[request] = image
        return image
    }

    public func clear() {
        generation = UUID()
        images.removeAll()
    }
}
