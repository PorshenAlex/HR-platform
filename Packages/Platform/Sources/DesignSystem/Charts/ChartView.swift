import DesignSystemCore
import SwiftUI

/// Графика дублируется видимыми строками. Для VoiceOver каждая пара значений — одна остановка.
public struct PulseChartView: View {
    @Environment(\.pulseTheme) private var theme
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    private let chart: PulseChart
    private let missing: String

    public init(_ chart: PulseChart, missing: String = "Нет данных") {
        self.chart = chart
        self.missing = missing
    }

    private var metrics: PulseMetrics.Chart { theme.metrics.chart }
    private var space: PulseMetrics.Spacing { theme.metrics.space }

    public var body: some View {
        if chart.isValid {
            VStack(alignment: .leading, spacing: space.block) {
                switch chart {
                case .bars:
                    legend(bars: true)
                case .columns:
                    if type.isAccessibilitySize || differentiate {
                        legend(bars: true)
                    } else {
                        ViewThatFits(in: .horizontal) {
                            columns
                            legend(bars: true)
                        }
                    }
                case .rings, .donut:
                    ViewThatFits(in: .horizontal) {
                        if !type.isAccessibilitySize {
                            HStack(spacing: space.block) {
                                rings
                                if case .rings = chart { compactLegend } else { legend() }
                            }
                        }
                        VStack(alignment: .leading, spacing: space.block) {
                            rings
                            legend()
                        }
                    }
                case .share:
                    PulsePlot(chart: chart)
                        .aspectRatio(4, contentMode: .fit)
                        .frame(maxWidth: metrics.shareWidth)
                    legend()
                case .stack:
                    PulsePlot(chart: chart).frame(height: metrics.stackHeight)
                    legend()
                case .trend:
                    PulsePlot(chart: chart).frame(height: metrics.trendHeight)
                    legend(numbered: true)
                case .radar:
                    PulsePlot(chart: chart)
                        .frame(width: metrics.radarSide, height: metrics.radarSide)
                        .frame(maxWidth: .infinity)
                    legend(numbered: true)
                }
            }
            .accessibilityElement(children: .contain)
        } else {
            Text(missing).pulseFont(.subheadline).foregroundStyle(theme.colors[.text(.secondary)])
        }
    }

    private var compactLegend: some View {
        let rows = chart.rows
        return VStack(alignment: .leading, spacing: space.row) {
            ForEach(rows.indices, id: \.self) { index in
                let item = rows[index]
                VStack(alignment: .leading, spacing: space.hair) {
                    HStack(spacing: space.small) {
                        if differentiate {
                            Text("\(index + 1).").pulseFont(.tag)
                        } else {
                            Circle().fill(theme.colors[.chart(chart.series(at: index))])
                                .frame(width: metrics.dot, height: metrics.dot)
                        }
                        Text(item.label).pulseFont(.caption).foregroundStyle(theme.colors[.text(.secondary)])
                    }
                    Text(item.text).pulseFont(.headline).monospacedDigit()
                    if let reference = item.reference {
                        Text("\(reference.label) \(reference.text)").pulseFont(.caption)
                            .foregroundStyle(theme.colors[.text(.secondary)])
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(item.label))
                .accessibilityValue(Text(item.spokenValue))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rings: some View {
        PulsePlot(chart: chart)
            .frame(width: metrics.ringSide, height: metrics.ringSide)
    }

    private func legend(bars: Bool = false, numbered: Bool = false) -> some View {
        let rows = chart.rows
        let ceiling = chart.ceiling
        return VStack(alignment: .leading, spacing: bars ? space.row : space.related) {
            ForEach(rows.indices, id: \.self) { index in
                let item = rows[index]
                let series = chart.series(at: index)
                VStack(alignment: .leading, spacing: space.tight) {
                    let layout = type.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: space.hair))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: space.related))
                    layout {
                        HStack(alignment: .firstTextBaseline, spacing: space.small) {
                            if numbered || differentiate {
                                Text("\(index + 1).").pulseFont(.tag)
                            } else if !bars {
                                Circle().fill(theme.colors[.chart(series)])
                                    .frame(width: metrics.dot, height: metrics.dot)
                            }
                            Text(item.label).pulseFont(.subheadline)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(item.text).pulseFont(.label).monospacedDigit().layoutPriority(1)
                    }
                    if let reference = item.reference {
                        Text("\(reference.label) \(reference.text)")
                            .pulseFont(.footnote)
                            .monospacedDigit()
                            .foregroundStyle(theme.colors[.text(.secondary)])
                    }
                    if bars {
                        track(item, ceiling: ceiling, series: series)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(item.label))
                .accessibilityValue(Text(item.spokenValue))
            }
        }
    }

    private func track(_ item: PulseDatum, ceiling: Double, series: PulseColor.Series) -> some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(theme.colors.ramp(.chart(series)))
                    .frame(width: width * (item.value / ceiling), height: metrics.bar)
                if let reference = item.reference {
                    let x = width * (reference.value / ceiling) - metrics.tick / 2
                    Capsule().fill(theme.colors[.chart(.marker)])
                        .frame(width: metrics.tick)
                        .offset(x: max(0, min(x, width - metrics.tick)))
                }
            }
            .frame(width: width, height: proxy.size.height, alignment: .leading)
        }
        .frame(height: metrics.bar + metrics.tick)
    }

    private var columns: some View {
        let offset = space.tight
        let rows = chart.rows
        let ceiling = chart.ceiling
        return HStack(alignment: .bottom, spacing: space.related) {
            ForEach(rows.indices, id: \.self) { index in
                let item = rows[index]
                VStack(spacing: space.small) {
                    ZStack(alignment: .bottom) {
                        if let ref = item.reference {
                            RoundedRectangle(cornerRadius: metrics.column * 0.26)
                                .fill(theme.colors[.chart(.referenceSoft)])
                                .frame(width: metrics.column, height: metrics.plotHeight * (ref.value / ceiling))
                        }
                        RoundedRectangle(cornerRadius: metrics.column * 0.18)
                            .fill(theme.colors.ramp(.chart(chart.series(at: index)), vertical: true))
                            .frame(width: metrics.column * (item.reference == nil ? 1 : 0.58),
                                   height: metrics.plotHeight * (item.value / ceiling))
                    }
                    .overlay(alignment: .top) {
                        Text(item.text).pulseFont(.tag).monospacedDigit()
                            .alignmentGuide(.top) { $0[.bottom] + offset }
                    }
                    .frame(height: metrics.plotHeight, alignment: .bottom)
                    .padding(.top, space.generous)
                    Text(item.label).pulseFont(.caption)
                    if let ref = item.reference {
                        Text("\(ref.label) \(ref.text)").pulseFont(.caption)
                            .foregroundStyle(theme.colors[.text(.secondary)])
                    }
                }
                .fixedSize()
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(item.label))
                .accessibilityValue(Text(item.spokenValue))
            }
        }
    }
}
