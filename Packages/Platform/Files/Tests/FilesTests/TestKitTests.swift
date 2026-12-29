import UIKit
import FilesAPI
import FilesTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let mock = MockImageLoader { _ in UIImage() }
    let request = ImageRequest(id: "a", maxPixelSize: 64)
    _ = try await mock.image(for: request)
    #expect(mock.cachedImage(for: request) != nil)
    mock.clear()
    #expect(mock.cachedImage(for: request) == nil)
}
