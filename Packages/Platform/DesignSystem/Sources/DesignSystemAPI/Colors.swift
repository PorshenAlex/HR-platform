import SwiftUI
import UIKit

public enum PulseColor: Hashable, Sendable {
    public enum Text: CaseIterable, Sendable {
        case primary, secondary, tertiary, accent, positive, warning, negative, onAccent
    }
    public enum Surface: CaseIterable, Sendable {
        case canvas, page, card, inset, glass, accent, track
    }
    public enum Series: CaseIterable, Sendable {
        case main, second, third, reference, referenceSoft, marker, rest
        case low, medium, high, positive, neutral, negative
    }
    public enum Tint: CaseIterable, Sendable {
        case brand, teal, pink, lilac, indigo, blue, orange, mint, green, red, purple, cyan, geography, income
    }

    case text(Text)
    case surface(Surface)
    case chart(Series)
    case tint(Tint)
    case shadow, outline
}

public struct PulseColors: Sendable {
    private var overrides: [PulseColor: UIColor] = [:]

    public subscript(_ token: PulseColor) -> Color {
        Color(uiColor: uiColor(token))
    }

    public mutating func set(_ color: UIColor?, for token: PulseColor) {
        overrides[token] = color
    }

    /// UIColor остаётся динамическим, в том числе при смене оформления открытого окна.
    public func uiColor(_ token: PulseColor) -> UIColor {
        if let color = overrides[token] { return color }
        switch token {
        case .text(let role):
            switch role {
            case .primary: return .label
            case .secondary: return .captionTone(alpha: 0.8)
            case .tertiary: return .captionTone(alpha: 0.55)
            case .accent: return readable(uiColor(.tint(.brand)))
            case .positive: return readable(.adaptive(0x078900, 0x74BD70))
            case .warning: return readable(.adaptive(0xC25C00, 0xFFA34D))
            case .negative: return readable(.systemRed)
            case .onAccent: return .white
            }
        case .surface(let role):
            switch role {
            case .page: return .systemBackground
            case .card: return .secondarySystemGroupedBackground
            case .inset: return .tertiarySystemGroupedBackground
            case .canvas: return .adaptive(0xF4F3F8, 0x09090D)
            case .glass: return .adaptive(0xFFFFFF, 0x38383D).withAlphaComponent(0.6)
            case .accent: return .rgb(0x5C4DF2)
            case .track: return .label.withAlphaComponent(0.08)
            }
        case .chart(let series):
            switch series {
            case .main: return uiColor(.tint(.brand))
            case .second: return .adaptive(0x0B9BB3, 0x1FA5BC)
            case .third: return .adaptive(0xE06A1B, 0xD9762E)
            case .reference: return .adaptive(0xB9B9C2, 0x6E6E76)
            case .referenceSoft: return .adaptive(0xDCDBE6, 0x3E3D48)
            case .marker: return .adaptive(0x332B5C, 0xEDEBFF)
            case .rest: return uiColor(.surface(.track))
            case .low: return muted(.main, amount: 0.62)
            case .medium: return muted(.main, amount: 0.34)
            case .high: return uiColor(.chart(.main))
            case .positive: return uiColor(.text(.positive))
            case .neutral: return muted(.reference, amount: 0.45)
            case .negative: return uiColor(.text(.warning))
            }
        case .tint(let role):
            switch role {
            case .brand: return .adaptive(0x5C4DF2, 0x8278FF)
            case .teal: return .rgb(0x1ABCDB)
            case .pink: return .rgb(0xF561A3)
            case .lilac: return .adaptive(0x754DB0, 0xC7ABF0)
            case .indigo: return .systemIndigo
            case .blue: return .systemBlue
            case .orange: return .systemOrange
            case .mint: return .systemMint
            case .green: return .systemGreen
            case .red: return .systemRed
            case .purple: return .systemPurple
            case .cyan: return .systemCyan
            case .geography: return .rgb(0xF28C33)
            case .income: return .rgb(0x21A138)
            }
        case .shadow: return UIColor { traits in
            traits.userInterfaceStyle == .dark ? .clear : .rgb(0x2E2166).withAlphaComponent(0.045)
        }
        case .outline: return UIColor { traits in
            if traits.accessibilityContrast == .high { return .separator }
            return traits.userInterfaceStyle == .dark ? .white.withAlphaComponent(0.06) : .clear
        }
        }
    }

    /// Исходный тон остаётся у иллюстрации. Для текста проверяем контраст с подложкой.
    public func label(_ tint: PulseColor.Tint, on surface: PulseColor.Surface = .card) -> Color {
        Color(uiColor: readable(uiColor(.tint(tint)), on: surface))
    }

    private func readable(_ color: UIColor, on surface: PulseColor.Surface = .card) -> UIColor {
        let background = uiColor(.surface(surface))
        return UIColor { traits in
            let base = color.resolvedColor(with: traits)
            let paper = background.resolvedColor(with: traits).luminance
            let end: CGFloat = paper < 0.18 ? 1 : 0
            let target: CGFloat = traits.accessibilityContrast == .high ? 7 : 4.5
            for step in 0...20 {
                let sample = base.mixed(toward: end, amount: CGFloat(step) / 20)
                let ink = sample.luminance
                if (max(ink, paper) + 0.05) / (min(ink, paper) + 0.05) >= target { return sample }
            }
            return UIColor(white: end, alpha: 1)
        }
    }

    private func muted(_ series: PulseColor.Series, amount: CGFloat) -> UIColor {
        let ink = uiColor(.chart(series))
        let paper = uiColor(.surface(.card))
        return UIColor { traits in
            ink.resolvedColor(with: traits).mixed(with: paper.resolvedColor(with: traits), amount: amount)
        }
    }

    public func ramp(_ token: PulseColor, vertical: Bool = false) -> LinearGradient {
        let base = uiColor(token)
        let start = UIColor { $0.accessibilityContrast == .high ? base :
            base.resolvedColor(with: $0).mixed(toward: 1, amount: 0.26)
        }
        return LinearGradient(colors: [Color(uiColor: start), Color(uiColor: base)],
                              startPoint: vertical ? .bottom : .leading, endPoint: vertical ? .top : .trailing)
    }
}

extension UIColor {
    static func rgb(_ value: UInt32) -> UIColor {
        UIColor(red: CGFloat(value >> 16 & 255) / 255, green: CGFloat(value >> 8 & 255) / 255,
                blue: CGFloat(value & 255) / 255, alpha: 1)
    }

    fileprivate static func adaptive(_ light: UInt32, _ dark: UInt32) -> UIColor {
        UIColor { .rgb($0.userInterfaceStyle == .dark ? dark : light) }
    }

    fileprivate static func captionTone(alpha: CGFloat) -> UIColor {
        UIColor { traits in
            let tone = UIColor.rgb(traits.userInterfaceStyle == .dark ? 0xEBEBF5 : 0x3C3C43)
            return tone.withAlphaComponent(traits.accessibilityContrast == .high ? 1 : alpha)
        }
    }

    fileprivate var luminance: CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: nil)
        func linear(_ c: CGFloat) -> CGFloat { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    fileprivate func mixed(toward end: CGFloat, amount: CGFloat) -> UIColor {
        mixed(with: UIColor(white: end, alpha: 1), amount: amount)
    }

    fileprivate func mixed(with other: UIColor, amount: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0
        guard other.getRed(&red, green: &green, blue: &blue, alpha: nil) else { return self }
        guard getRed(&r, green: &g, blue: &b, alpha: nil) else { return self }
        func channel(_ c: CGFloat, _ end: CGFloat) -> CGFloat { c + amount * (end - c) }
        return UIColor(red: channel(r, red), green: channel(g, green), blue: channel(b, blue), alpha: 1)
    }
}
