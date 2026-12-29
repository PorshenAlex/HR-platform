import Foundation

public protocol ImageDiskCaching: Actor {
    func data(for request: ImageRequest, limit: Int) throws -> Data?
    func store(_ data: Data, for request: ImageRequest) throws
    func usage() throws -> Int
    func clear() throws
}
