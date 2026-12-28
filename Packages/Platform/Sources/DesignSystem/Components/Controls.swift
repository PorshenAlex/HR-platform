import DesignSystemCore
import SwiftUI

public struct PulseButtonView: View {
    public enum Configuration {
        case primary(title: String, action: @MainActor () -> Void)
        case secondary(title: String, action: @MainActor () -> Void)
        case icon(PulseIcon, label: String, action: @MainActor () -> Void)
    }

    @Environment(\.pulseTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.dynamicTypeSize) private var type
    private let configuration: Configuration

    public init(_ configuration: Configuration) { self.configuration = configuration }

    public var body: some View {
        switch configuration {
        case let .primary(title, action):
            actionButton(title, primary: true, action: action)
        case let .secondary(title, action):
            actionButton(title, primary: false, action: action)
        case let .icon(icon, label, action):
            Button(action: action) {
                Image(systemName: theme.icons[icon])
                    .pulseFont(.bodyMedium)
                    .foregroundStyle(theme.colors[.text(.primary)])
                    .frame(minWidth: target, minHeight: target)
                    .contentShape(Circle())
                    .accessibilityHidden(true)
            }
            .buttonStyle(PulsePressStyle())
            .background(opaque ? AnyShapeStyle(theme.colors[.surface(.card)]) : AnyShapeStyle(.regularMaterial),
                        in: Circle())
            .accessibilityLabel(Text(label))
        }
    }

    private var target: CGFloat { max(44, theme.metrics.target) }

    @ViewBuilder private func actionButton(_ title: String, primary: Bool,
                                           action: @escaping @MainActor () -> Void) -> some View {
        let large = type.isAccessibilitySize
        let shape = large ? AnyShape(RoundedRectangle(cornerRadius: theme.metrics.insetRadius)) : AnyShape(Capsule())
        let button = Button(action: action) {
            Text(title)
                .pulseFont(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, large ? theme.metrics.space.label : theme.metrics.space.group)
                .padding(.vertical, theme.metrics.space.row)
                .frame(maxWidth: large ? theme.metrics.messageWidth : theme.metrics.buttonWidth, minHeight: target)
                .contentShape(shape)
        }
        let ink = theme.colors[.text(primary ? .onAccent : .accent)]
        let fill = theme.colors[.surface(primary ? .accent : .inset)]
        #if compiler(>=6.2)
        if #available(iOS 26, *), !opaque, primary, !large {
            button.buttonStyle(.glassProminent).buttonBorderShape(.capsule).tint(fill).foregroundStyle(ink)
        } else {
            button.buttonStyle(PulsePressStyle()).foregroundStyle(ink).background(fill, in: shape)
        }
        #else
        button.buttonStyle(PulsePressStyle()).foregroundStyle(ink).background(fill, in: shape)
        #endif
    }
}

public struct PulsePressStyle: ButtonStyle {
    @Environment(\.pulseTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.isEnabled) private var enabled
    private let card: Bool

    public init(card: Bool = false) { self.card = card }

    public func makeBody(configuration: Configuration) -> some View {
        let scale = card ? theme.motion.cardPressScale : theme.motion.pressScale
        configuration.label
            .scaleEffect(configuration.isPressed && !reduced ? scale : 1)
            .opacity(!enabled ? 0.5 : configuration.isPressed ? 0.9 : 1)
            .animation(reduced ? nil : theme.motion.press, value: configuration.isPressed)
    }
}

public struct PulseTagView: View {
    public enum Configuration {
        case tag(String, icon: PulseIcon? = nil, tone: PulseColor.Text = .secondary)
        /// Направление и смысл изменения независимы. Например, снижение числа ошибок полезно.
        case delta(String, direction: Direction, assessment: Assessment, description: String)
    }

    public enum Direction { case up, down, unchanged }
    public enum Assessment { case good, bad, neutral }

    @Environment(\.pulseTheme) private var theme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    private let configuration: Configuration

    public init(_ configuration: Configuration) { self.configuration = configuration }

    public var body: some View {
        switch configuration {
        case let .tag(text, icon, tone):
            label(text, icon: icon, tone: tone).accessibilityLabel(Text(text))
        case let .delta(text, direction, assessment, description):
            let icon: PulseIcon? = direction == .up ? .increase : direction == .down ? .decrease : nil
            let tone: PulseColor.Text = assessment == .good ? .positive : assessment == .bad ? .warning : .secondary
            label(differentiate ? "\(text) · \(description)" : text, icon: icon, tone: tone)
                .accessibilityLabel(Text(description))
                .accessibilityValue(Text(text))
        }
    }

    private func label(_ text: String, icon: PulseIcon?, tone: PulseColor.Text) -> some View {
        let color = theme.colors[.text(tone)]
        return HStack(spacing: theme.metrics.space.tight) {
            if let icon { Image(systemName: theme.icons[icon]).accessibilityHidden(true) }
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .pulseFont(.tag)
        .monospacedDigit()
        .padding(.horizontal, theme.metrics.space.label)
        .padding(.vertical, theme.metrics.space.tight)
        .foregroundStyle(color)
        .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: theme.metrics.insetRadius))
        .accessibilityElement(children: .ignore)
    }
}

public struct PulseFactView: View {
    public enum Configuration {
        case line(label: String, value: String)
        case tile(label: String, value: String, icon: PulseIcon, tint: PulseColor.Tint = .brand)
    }

    @Environment(\.pulseTheme) private var theme
    private let configuration: Configuration

    public init(_ configuration: Configuration) { self.configuration = configuration }

    public var body: some View {
        switch configuration {
        case let .line(label, value):
            line(label, value)
        case let .tile(label, value, icon, tint):
            HStack(alignment: .top, spacing: theme.metrics.space.label) {
                Image(systemName: theme.icons[icon])
                    .pulseFont(.label)
                    .foregroundStyle(theme.colors.label(tint, on: .inset))
                    .accessibilityHidden(true)
                line(label, value)
            }
            .padding(theme.metrics.space.row)
            .background(theme.colors[.surface(.inset)], in: RoundedRectangle(cornerRadius: theme.metrics.insetRadius))
        }
    }

    private func line(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: theme.metrics.space.hair) {
            Text(label).pulseFont(.caption).foregroundStyle(theme.colors[.text(.secondary)])
            Text(value).pulseFont(.label)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(value))
    }
}
