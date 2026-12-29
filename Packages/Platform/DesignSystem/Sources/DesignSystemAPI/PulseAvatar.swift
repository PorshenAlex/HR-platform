import SwiftUI

public struct PulseAvatar {
    public let name: String
    public let photo: Image?
    public let identity: PulseIdentity
    public let initials: String

    public init(name: String, photo: Image? = nil, identity: PulseIdentity? = nil) {
        self.name = name
        self.photo = photo
        self.initials = String(name.split(whereSeparator: \.isWhitespace).prefix(2).compactMap(\.first)).uppercased()
        self.identity = identity ?? .stable(for: initials)
    }
}
