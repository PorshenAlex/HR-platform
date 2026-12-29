import DesignSystemAPI
import SwiftUI
import UIKit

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
