import SwiftUI
import UIKit

public enum PulseTextStyle: CaseIterable, Sendable {
    case screen, section, metric, largeMetric, detailMetric
    case title, headline, body, bodyMedium, subheadline, label, segment, footnote, caption, tag, code
}

public struct PulseFont: Sendable {
    public var size: CGFloat
    public var weight: UIFont.Weight
    public var design: UIFontDescriptor.SystemDesign
    public var relativeTo: UIFont.TextStyle

    public init(_ size: CGFloat, weight: UIFont.Weight = .regular,
                design: UIFontDescriptor.SystemDesign = .default, relativeTo: UIFont.TextStyle) {
        self.size = size
        self.weight = weight
        self.design = design
        self.relativeTo = relativeTo
    }

    public func uiFont(for traits: UITraitCollection) -> UIFont {
        let scale = UIFontMetrics(forTextStyle: relativeTo)
        let points = scale.scaledValue(for: size, compatibleWith: traits)
        let base = UIFont.systemFont(ofSize: points, weight: traits.legibilityWeight == .bold ? bold : weight)
        guard let descriptor = base.fontDescriptor.withDesign(design) else { return base }
        return UIFont(descriptor: descriptor, size: points)
    }

    private var bold: UIFont.Weight {
        switch weight {
        case .ultraLight: .regular
        case .thin: .medium
        case .light, .regular: .semibold
        case .medium, .semibold: .bold
        case .bold: .heavy
        default: .black
        }
    }
}

public struct PulseTypography: Sendable {
    /// Инициалы входят в рисунок аватара. Полное имя рядом с ним растёт по Dynamic Type.
    public var initialsRatio: CGFloat = 0.4

    public func initials(side: CGFloat, weight: LegibilityWeight?) -> Font {
        .system(size: side * initialsRatio, weight: weight == .bold ? .bold : .semibold, design: .rounded)
    }

    private var overrides: [PulseTextStyle: PulseFont] = [:]

    public subscript(_ style: PulseTextStyle) -> PulseFont {
        get {
            if let custom = overrides[style] { return custom }
            switch style {
            case .screen: return .init(42, weight: .bold, design: .rounded, relativeTo: .largeTitle)
            case .section: return .init(26, weight: .bold, design: .rounded, relativeTo: .title1)
            case .metric: return .init(38, weight: .bold, design: .rounded, relativeTo: .largeTitle)
            case .largeMetric: return .init(46, weight: .bold, design: .rounded, relativeTo: .largeTitle)
            case .detailMetric: return .init(64, weight: .bold, design: .rounded, relativeTo: .largeTitle)
            case .title: return .init(22, weight: .bold, relativeTo: .title2)
            case .headline: return .init(17, weight: .semibold, relativeTo: .headline)
            case .body: return .init(17, relativeTo: .body)
            case .bodyMedium: return .init(17, weight: .medium, relativeTo: .body)
            case .subheadline: return .init(15, relativeTo: .subheadline)
            case .label: return .init(15, weight: .semibold, relativeTo: .subheadline)
            case .segment: return .init(15, weight: .medium, relativeTo: .subheadline)
            case .footnote: return .init(13, relativeTo: .footnote)
            case .caption: return .init(12, relativeTo: .caption1)
            case .tag: return .init(12, weight: .semibold, relativeTo: .caption1)
            case .code: return .init(15, design: .monospaced, relativeTo: .subheadline)
            }
        }
        set { overrides[style] = newValue }
    }
}

private struct PulseFontModifier: ViewModifier {
    @Environment(\.pulseTheme) private var theme
    @Environment(\.dynamicTypeSize) private var size
    @Environment(\.legibilityWeight) private var weight
    let style: PulseTextStyle

    func body(content: Content) -> some View {
        let traits = UITraitCollection {
            $0.preferredContentSizeCategory = UIContentSizeCategory(size)
            $0.legibilityWeight = weight == .bold ? .bold : .regular
        }
        content.font(Font(theme.typography[style].uiFont(for: traits)))
    }
}

public extension View {
    func pulseFont(_ style: PulseTextStyle) -> some View {
        modifier(PulseFontModifier(style: style))
    }
}
