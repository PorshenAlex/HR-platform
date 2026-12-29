import UIKit

public struct ImageRequest: Hashable, Sendable {
    /// A stable resource identifier including the revision of the image.
    public let id: String
    public let maxPixelSize: Int

    public init(id: String, maxPixelSize: Int) {
        self.id = id
        self.maxPixelSize = maxPixelSize
    }
}

public enum ImageLoadingError: Error, Sendable {
    case invalidRequest, oversized, decoding
}

@MainActor
public protocol ImageLoading: AnyObject {
    func cachedImage(for request: ImageRequest) -> UIImage?
    func image(for request: ImageRequest) async throws -> UIImage
    func clear()
}
