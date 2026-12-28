import DesignSystemCore
import SwiftUI

/// Все подписи остаются вне Canvas и масштабируются без ограничения.
struct PulsePlot: View {
    @Environment(\.pulseTheme) private var theme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiate
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.legibilityWeight) private var weight
    let chart: PulseChart

    private var tokens: PulseMetrics.Chart { theme.metrics.chart }
    private var stroke: CGFloat { contrast == .increased ? 3 : 2 }

    var body: some View {
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            switch chart {
            case .rings(let rows): rings(rows, in: &context, size: size)
            case .donut: distribution(in: &context, size: size, round: true)
            case .stack: distribution(in: &context, size: size, round: false)
            case .share(let item): share(item, in: &context, size: size)
            case .trend(let rows): trend(rows, in: &context, size: size)
            case .radar(let rows, let maximum): radar(rows, maximum: maximum, in: &context, size: size)
            case .bars, .columns: break
            }
        }
        .accessibilityHidden(true)
    }

    private func rings(_ rows: [PulseDatum], in context: inout GraphicsContext, size: CGSize) {
        let radius = min(size.width, size.height) / 2
        let step = min(tokens.ringWidth + tokens.segmentGap, radius / CGFloat(rows.count))
        let line = min(tokens.ringWidth, step * 0.8)
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        for (index, row) in rows.enumerated() {
            let r = radius - CGFloat(index) * step - line / 2
            let color = theme.colors[.chart(chart.series(at: index))]
            let circle = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r))
            context.stroke(circle, with: .color(color.opacity(0.15)), lineWidth: line)
            var arc = Path()
            arc.addArc(center: center, radius: r, startAngle: .degrees(-90),
                       endAngle: .degrees(360 * row.value - 90), clockwise: false)
            if row.value > 0 {
                context.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: line, lineCap: .round))
            }
            if let ref = row.reference {
                let angle = (ref.value * 2 - 0.5) * .pi
                let marker = CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
                context.fill(dot(marker, radius: line * 0.35), with: .color(theme.colors[.chart(.marker)]))
            }
        }
    }

    private func distribution(in context: inout GraphicsContext, size: CGSize, round: Bool) {
        let parts = chart.portions
        let count = CGFloat(parts.filter { $0 > 0 }.count)
        let gap = min(tokens.segmentGap, size.width / max(1, count * 2))
        let available = size.width - gap * max(count - 1, 0)
        let radius = min(size.width, size.height) / 2
        let line = min(tokens.ringWidth * 1.5, radius * 0.5)
        var start: CGFloat = 0
        var x: CGFloat = 0
        for (index, fraction) in parts.enumerated() where fraction > 0 {
            let ink = GraphicsContext.Shading.color(theme.colors[.chart(chart.series(at: index))])
            if round {
                let angle = start * 360 - 90
                let trim = count > 1 ? min(1.5, fraction * 45) : 0
                var arc = Path()
                arc.addArc(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: radius - line / 2,
                           startAngle: .degrees(angle + trim), endAngle: .degrees(angle + fraction * 360 - trim),
                           clockwise: false)
                context.stroke(arc, with: ink, lineWidth: line)
                start += fraction
            } else {
                let width = available * fraction
                let rect = CGRect(x: x, y: 0, width: width, height: size.height)
                context.fill(Path(roundedRect: rect, cornerRadius: min(tokens.stackRadius, width / 2)), with: ink)
                x += width + gap
            }
        }
    }

    private func share(_ item: PulseDatum, in context: inout GraphicsContext, size: CGSize) {
        let cell = min(size.width / 20, size.height / 5)
        let count = Int((item.value * 100).rounded())
        let reference = Int(((item.reference?.value ?? 0) * 100).rounded())
        for index in 0..<100 {
            let center = CGPoint(x: (CGFloat(index / 5) + 0.5) * cell, y: (CGFloat(index % 5) + 0.5) * cell)
            let series: PulseColor.Series = index < count ? chart.series(at: 0) : index < reference ? .reference : .rest
            let circle = dot(center, radius: cell * 0.37)
            context.fill(circle, with: .color(theme.colors[.chart(series)]))
            if differentiate && index < count {
                context.fill(dot(center, radius: cell * 0.14), with: .color(theme.colors[.surface(.card)]))
            }
        }
        if item.reference != nil {
            let x = (CGFloat(reference) / 5 * cell).rounded()
            var line = Path()
            line.move(to: CGPoint(x: x, y: 0))
            line.addLine(to: CGPoint(x: x, y: cell * 5))
            context.stroke(line, with: .color(theme.colors[.chart(.marker)]), lineWidth: stroke)
        }
    }

    private func trend(_ rows: [PulseDatum], in context: inout GraphicsContext, size: CGSize) {
        let values = rows.map(\.value) + rows.compactMap(\.reference?.value)
        let scale = max(values.map(abs).max() ?? 0, Double.leastNormalMagnitude)
        let low = (values.min() ?? 0) / scale
        let high = (values.max() ?? 0) / scale
        var area = CGRect(origin: .zero, size: size).insetBy(dx: tokens.dot, dy: tokens.dot)
        let showLabels = !type.isAccessibilitySize && size.width / CGFloat(rows.count) >= axisSpacing
        if showLabels { area.size.height -= axisSpacing }
        for index in 0...4 {
            let y = area.minY + area.height * CGFloat(index) / 4
            var rule = Path()
            rule.move(to: CGPoint(x: area.minX, y: y))
            rule.addLine(to: CGPoint(x: area.maxX, y: y))
            context.stroke(rule, with: .color(theme.colors[.chart(.rest)]), lineWidth: 1)
        }
        func point(_ index: Int, _ value: Double) -> CGPoint {
            let x = rows.count == 1 ? 0.5 : CGFloat(index) / CGFloat(rows.count - 1)
            let y = high == low ? 0.5 : (high - value / scale) / (high - low)
            return CGPoint(x: area.minX + x * area.width, y: area.minY + y * area.height)
        }
        if showLabels {
            for index in rows.indices {
                let x = point(index, rows[index].value).x
                context.draw(axisLabel(index), at: CGPoint(x: x, y: area.maxY + axisSpacing / 2))
            }
        }
        for reference in [true, false] {
            var previous: CGPoint?
            for (index, row) in rows.enumerated() {
                guard let value = reference ? row.reference?.value : row.value else {
                    previous = nil
                    continue
                }
                let current = point(index, value)
                drawSeries([previous, current].compactMap { $0 }, closed: false, reference: reference, in: &context)
                previous = current
            }
        }
    }

    private func radar(_ rows: [PulseDatum], maximum: Double, in context: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let edge = min(center.x, center.y)
        let showLabels = !type.isAccessibilitySize && edge * 2 * .pi > CGFloat(rows.count) * axisSpacing * 1.5
        let radius = max(0, edge - (showLabels ? axisSpacing : tokens.dot))
        func point(_ index: Int, fraction: Double) -> CGPoint {
            let angle = (Double(index) * 2 / Double(rows.count) - 0.5) * .pi
            return CGPoint(x: center.x + radius * fraction * cos(angle),
                           y: center.y + radius * fraction * sin(angle))
        }
        var grid = Path()
        for level in 1...5 {
            grid.addLines(rows.indices.map { point($0, fraction: Double(level) / 5) })
            grid.closeSubpath()
        }
        for index in rows.indices {
            grid.move(to: center)
            grid.addLine(to: point(index, fraction: 1))
            if showLabels && radius > 0 {
                context.draw(axisLabel(index), at: point(index, fraction: 1 + axisSpacing / (2 * radius)))
            }
        }
        context.stroke(grid, with: .color(theme.colors[.chart(.reference)]), lineWidth: 1)
        let references = rows.compactMap(\.reference)
        if references.count == rows.count {
            drawSeries(rows.indices.map { point($0, fraction: references[$0].value / maximum) },
                       closed: true, reference: true, in: &context)
        }
        drawSeries(rows.indices.map { point($0, fraction: rows[$0].value / maximum) },
                   closed: true, reference: false, in: &context)
    }

    private var axisSpacing: CGFloat { theme.metrics.space.generous }

    private func axisLabel(_ index: Int) -> Text {
        let traits = UITraitCollection {
            $0.preferredContentSizeCategory = UIContentSizeCategory(type)
            $0.legibilityWeight = weight == .bold ? .bold : .regular
        }
        let font = theme.typography[.tag].uiFont(for: traits)
        return Text("\(index + 1)").font(Font(font)).foregroundStyle(theme.colors[.text(.secondary)])
    }

    private func drawSeries(_ points: [CGPoint], closed: Bool, reference: Bool,
                            in context: inout GraphicsContext) {
        let ink = theme.colors[.chart(reference ? .marker : .main)]
        var path = Path()
        path.addLines(points)
        if closed {
            path.closeSubpath()
            if !reference { context.fill(path, with: .color(ink.opacity(0.15))) }
        }
        context.stroke(path, with: .color(ink), style: StrokeStyle(lineWidth: stroke, dash: reference ? [5, 4] : []))
        for point in points {
            let marker = dot(point, radius: tokens.dot / 2)
            context.fill(marker, with: .color(reference ? theme.colors[.surface(.card)] : ink))
            if reference { context.stroke(marker, with: .color(ink), lineWidth: stroke) }
        }
    }

    private func dot(_ center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}
