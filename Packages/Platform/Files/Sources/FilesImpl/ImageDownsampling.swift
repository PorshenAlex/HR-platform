import ImageIO
import UIKit

public enum ImageDownsampling {
    /// Read directly from a local file without decoding the original full-size bitmap.
    public static func decodeImage(at url: URL, maxPixelSize: Int) -> UIImage? {
        guard url.isFileURL,
              let source = CGImageSourceCreateWithURL(url as CFURL, options) else { return nil }
        return thumbnail(source, maxPixelSize: maxPixelSize)
    }

    public static func decodeImage(data: Data, maxPixelSize: Int) -> UIImage? {
        guard !data.isEmpty, let source = CGImageSourceCreateWithData(data as CFData, options) else { return nil }
        return thumbnail(source, maxPixelSize: maxPixelSize)
    }

    private static var options: CFDictionary {
        [kCGImageSourceShouldCache: false] as CFDictionary
    }

    private static func thumbnail(_ source: CGImageSource, maxPixelSize: Int) -> UIImage? {
        guard (1...4096).contains(maxPixelSize) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: image)
    }
}
