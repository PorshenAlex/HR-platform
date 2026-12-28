import SwiftUI

/// Тема хранится по значению. Экран может изменить отдельную роль для своего поддерева.
public struct PulseTheme: Sendable {
    public var colors = PulseColors()
    public var typography = PulseTypography()
    public var icons = PulseIcons()
    public var metrics = PulseMetrics()
    public var motion = PulseMotion()

    public init() {}
}

private enum PulseThemeKey: EnvironmentKey {
    static let defaultValue = PulseTheme()
}

public extension EnvironmentValues {
    var pulseTheme: PulseTheme {
        get { self[PulseThemeKey.self] }
        set { self[PulseThemeKey.self] = newValue }
    }
}

public struct PulseMotion: Sendable {
    public var pressScale: CGFloat = 0.95
    public var cardPressScale: CGFloat = 0.985
    public var press = Animation.spring(response: 0.28, dampingFraction: 0.6)
    public var sidebar = Animation.smooth(duration: 0.4)
}

public struct PulseMetrics: Sendable {
    public struct Spacing: Sendable {
        public var hair: CGFloat = 2
        public var tight: CGFloat = 4
        public var small: CGFloat = 6
        public var related: CGFloat = 8
        public var label: CGFloat = 10
        public var row: CGFloat = 12
        public var block: CGFloat = 14
        public var group: CGFloat = 16
        public var section: CGFloat = 20
        public var generous: CGFloat = 24
        public var page: CGFloat = 32
    }

    public struct Card: Sendable {
        public var radius: CGFloat
        public var padding: CGFloat
        public var spacing: CGFloat

        public init(radius: CGFloat, padding: CGFloat, spacing: CGFloat) {
            self.radius = radius
            self.padding = padding
            self.spacing = spacing
        }
    }

    public struct Chart: Sendable {
        public var bar: CGFloat = 10
        public var tick: CGFloat = 4
        public var column: CGFloat = 44
        public var plotHeight: CGFloat = 128
        public var trendHeight: CGFloat = 190
        public var radarSide: CGFloat = 160
        public var ringSide: CGFloat = 98
        public var ringWidth: CGFloat = 12
        public var segmentGap: CGFloat = 3
        public var stackHeight: CGFloat = 32
        public var stackRadius: CGFloat = 9
        public var dot: CGFloat = 8
        public var shareWidth: CGFloat = 340
    }

    public var space = Spacing()
    public var chart = Chart()
    public var profile = Card(radius: 26, padding: 18, spacing: 16)
    public var widget = Card(radius: 26, padding: 20, spacing: 16)
    public var detail = Card(radius: 34, padding: 22, spacing: 20)
    public var board = Card(radius: 22, padding: 13, spacing: 10)
    public var insetRadius: CGFloat = 20
    public var shadowRadius: CGFloat = 16
    public var shadowOffset: CGFloat = 6
    public var target: CGFloat = 44
    public var buttonWidth: CGFloat = 320
    public var messageWidth: CGFloat = 460
    public var avatarSide: CGFloat = 40
    public var tileAvatarSide: CGFloat = 64
    public var portraitSide: CGFloat = 96
    public var avatarCornerRatio: CGFloat = 0.3
    public var avatarOutline: CGFloat = 0.5
    public var avatarOverlap: CGFloat = 6
    public var avatarCut: CGFloat = 1.5
    public var avatarStackSide: CGFloat = 30

    public func pageInset(width: CGFloat) -> CGFloat {
        width < 900 ? space.section : space.page
    }

    /// По ширине доступной области, включая режим нескольких окон на iPad.
    public func columns(width: CGFloat, type: DynamicTypeSize) -> Int {
        let count = switch width {
        case 1100...: 4
        case 740...: 3
        case 480...: 2
        default: 1
        }
        if type <= .xLarge { return count }
        if type <= .xxxLarge { return max(count - 1, 1) }
        if type <= .accessibility2 && width >= 1000 { return 2 }
        return 1
    }
}
