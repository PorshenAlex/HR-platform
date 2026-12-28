import DesignSystemCore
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

public struct PulseCardView<Content: View>: View {
    public enum Style { case profile, widget, detail, board }

    @Environment(\.pulseTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var opaque
    private let header: PulseCardHeader?
    private let style: Style
    private let content: Content

    public init(_ header: PulseCardHeader? = nil, style: Style = .profile, @ViewBuilder content: () -> Content) {
        self.header = header
        self.style = style
        self.content = content()
    }

    private var layout: PulseMetrics.Card {
        switch style {
        case .profile: theme.metrics.profile
        case .widget: theme.metrics.widget
        case .detail: theme.metrics.detail
        case .board: theme.metrics.board
        }
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: layout.radius, style: .continuous)
        VStack(alignment: .leading, spacing: theme.metrics.space.row) {
            if let header {
                VStack(alignment: .leading, spacing: theme.metrics.space.hair) {
                    HStack(alignment: .firstTextBaseline, spacing: theme.metrics.space.related) {
                        if let icon = header.icon {
                            Image(systemName: theme.icons[icon])
                                .symbolRenderingMode(.hierarchical)
                                .accessibilityHidden(true)
                        }
                        Text(header.title).accessibilityAddTraits(.isHeader)
                    }
                    .pulseFont(.label)
                    .foregroundStyle(header.tint.map { theme.colors.label($0) } ?? theme.colors[.text(.primary)])
                    if let subtitle = header.subtitle {
                        Text(subtitle).pulseFont(.footnote).foregroundStyle(theme.colors[.text(.secondary)])
                    }
                }
            }
            content
        }
        .multilineTextAlignment(.leading)
        .padding(layout.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            shape.fill(theme.colors[.surface(.card)])
                .overlay(shape.strokeBorder(theme.colors[.outline]))
                .shadow(color: opaque ? .clear : theme.colors[.shadow],
                        radius: theme.metrics.shadowRadius, y: theme.metrics.shadowOffset)
        }
        .contentShape(shape)
        .accessibilityElement(children: .contain)
    }
}

/// Сетка с общей высотой карточек ряда. Не требует GeometryReader вокруг ScrollView.
public struct PulseCardGrid<Content: View>: View {
    @Environment(\.pulseTheme) private var theme
    @Environment(\.dynamicTypeSize) private var type
    private let content: Content

    public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: some View {
        CardRows(metrics: theme.metrics, type: type) { content }
    }
}

private struct CardRows: Layout {
    let metrics: PulseMetrics
    let type: DynamicTypeSize

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? metrics.messageWidth
        let height = frames(width: width, subviews: subviews).last?.maxY ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, frame) in zip(subviews, frames(width: bounds.width, subviews: subviews)) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                       anchor: .topLeading, proposal: ProposedViewSize(frame.size))
        }
    }

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        let columns = metrics.columns(width: width, type: type)
        let gap = metrics.widget.spacing
        var y: CGFloat = 0
        var result: [CGRect] = []
        for start in stride(from: 0, to: subviews.count, by: columns) {
            let end = min(subviews.count, start + columns)
            let count = CGFloat(end - start)
            let cell = max(0, (width - (count - 1) * gap) / count)
            let proposal = ProposedViewSize(width: cell, height: nil)
            let height = subviews[start..<end].map { $0.sizeThatFits(proposal).height }.max() ?? 0
            for index in start..<end {
                result.append(CGRect(x: CGFloat(index - start) * (cell + gap), y: y, width: cell, height: height))
            }
            y += height + gap
        }
        return result
    }
}
