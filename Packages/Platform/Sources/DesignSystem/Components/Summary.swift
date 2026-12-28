import DesignSystemCore
import SwiftUI

/// Общий виджет для главной, аналитики и ответа помощника.
public struct PulseMetricView: View {
    public enum Configuration {
        case metric(PulseCardHeader, value: String, caption: String, delta: PulseTagView.Configuration? = nil,
                    chart: PulseChart? = nil)
        case unavailable(PulseCardHeader, reason: String)
    }

    @Environment(\.pulseTheme) private var theme
    private let configuration: Configuration

    public init(_ configuration: Configuration) { self.configuration = configuration }

    public var body: some View {
        switch configuration {
        case let .unavailable(header, reason):
            PulseCardView(header, style: .widget) {
                PulseStatusView(.message(title: "Пока нет данных", detail: reason))
            }
        case let .metric(header, value, caption, delta, chart):
            PulseCardView(header, style: .widget) {
                VStack(alignment: .leading, spacing: theme.metrics.space.small) {
                    Text(value).pulseFont(.metric).monospacedDigit()
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: theme.metrics.space.related) { description(caption, delta) }
                            .fixedSize()
                        VStack(alignment: .leading, spacing: theme.metrics.space.small) { description(caption, delta) }
                    }
                }
                .accessibilityElement(children: .combine)
                if let chart { PulseChartView(chart) }
            }
        }
    }

    @ViewBuilder private func description(_ caption: String, _ delta: PulseTagView.Configuration?) -> some View {
        Text(caption).pulseFont(.subheadline).foregroundStyle(theme.colors[.text(.secondary)])
        if let delta { PulseTagView(delta) }
    }
}

public struct PulseEventView: View {
    public struct Configuration {
        public let when: String
        public let value: String
        public let caption: String
        public let title: String
        public let detail: String
        public let tint: PulseColor.Tint

        public init(when: String, value: String, caption: String, title: String,
                    detail: String, tint: PulseColor.Tint) {
            self.when = when
            self.value = value
            self.caption = caption
            self.title = title
            self.detail = detail
            self.tint = tint
        }
    }

    @Environment(\.pulseTheme) private var theme
    private let event: Configuration

    public init(_ configuration: Configuration) { event = configuration }

    public var body: some View {
        PulseCardView(style: .widget) {
            Text(event.when).pulseFont(.label).foregroundStyle(theme.colors.label(event.tint))
            VStack(alignment: .leading, spacing: 0) {
                Text(event.value).pulseFont(.largeMetric).monospacedDigit()
                Text(event.caption).pulseFont(.subheadline).foregroundStyle(theme.colors[.text(.secondary)])
            }
            VStack(alignment: .leading, spacing: theme.metrics.space.hair) {
                Text(event.title).pulseFont(.headline)
                Text(event.detail).pulseFont(.subheadline).foregroundStyle(theme.colors[.text(.secondary)])
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(event.title), \(event.when)"))
        .accessibilityValue(Text("\(event.value) \(event.caption). \(event.detail)"))
    }
}
