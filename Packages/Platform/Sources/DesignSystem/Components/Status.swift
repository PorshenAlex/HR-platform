import DesignSystemCore
import SwiftUI

public struct PulseStatusView: View {
    public enum Configuration {
        case loading(String)
        case message(title: String, detail: String, icon: PulseIcon? = nil)
    }

    @Environment(\.pulseTheme) private var theme
    private let configuration: Configuration

    public init(_ configuration: Configuration) { self.configuration = configuration }

    public var body: some View {
        switch configuration {
        case let .loading(text):
            ProgressView { Text(text).pulseFont(.body) }
                .controlSize(.large)
                .accessibilityLabel(Text(text))
        case let .message(title, detail, icon):
            VStack(alignment: .leading, spacing: theme.metrics.space.small) {
                HStack(alignment: .firstTextBaseline, spacing: theme.metrics.space.small) {
                    if let icon {
                        Image(systemName: theme.icons[icon]).accessibilityHidden(true)
                    }
                    Text(title)
                }
                .pulseFont(.headline)
                Text(detail).pulseFont(.subheadline)
            }
            .foregroundStyle(theme.colors[.text(.secondary)])
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(title))
            .accessibilityValue(Text(detail))
        }
    }
}

/// Общая компоновка окна доступа и состояний с единственным действием.
public struct PulseActionPage<Content: View>: View {
    @Environment(\.pulseTheme) private var theme
    @Environment(\.dynamicTypeSize) private var type
    private let title: String
    private let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: theme.metrics.space.section) {
                    Text(title).pulseFont(.screen).accessibilityAddTraits(.isHeader)
                    content
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: theme.metrics.messageWidth)
                .padding(.horizontal, type.isAccessibilitySize ? theme.metrics.space.row : theme.metrics.pageInset(width: proxy.size.width))
                .padding(.vertical, theme.metrics.target + theme.metrics.space.row)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(theme.colors[.surface(.page)].ignoresSafeArea())
        .tint(theme.colors[.text(.accent)])
    }
}
