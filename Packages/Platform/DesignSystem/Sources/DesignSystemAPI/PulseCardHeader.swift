import SwiftUI

public struct PulseCardHeader: Sendable {
    public let title: String
    public let subtitle: String?
    public let icon: PulseIcon?
    public let tint: PulseColor.Tint?

    public init(_ title: String, subtitle: String? = nil, icon: PulseIcon? = nil, tint: PulseColor.Tint? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.tint = tint
    }
}
