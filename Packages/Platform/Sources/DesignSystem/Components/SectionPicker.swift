import DesignSystemCore
import SwiftUI

/// Если подписи не помещаются целиком, те же варианты открываются системным меню.
public struct PulseSectionPicker<Value: Hashable>: View {
    @Environment(\.pulseTheme) private var theme
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Binding private var selection: Value
    private let label: String
    private let options: [Value]
    private let title: (Value) -> String

    public init(_ label: String, options: [Value], selection: Binding<Value>, title: @escaping (Value) -> String) {
        self.label = label
        self.options = options
        self._selection = selection
        self.title = title
    }

    public var body: some View {
        let metrics = theme.metrics
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                ForEach(options, id: \.self) { option in
                    let selected = selection == option
                    Button { selection = option } label: {
                        Text(title(option))
                            .pulseFont(.segment)
                            .fixedSize()
                            .padding(.horizontal, metrics.space.group)
                            .frame(minWidth: metrics.target, minHeight: metrics.target)
                            .foregroundStyle(theme.colors[.text(.primary)])
                            .background(selected ? theme.colors[.surface(.track)] : .clear, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PulsePressStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(metrics.space.tight)
            .background(opaque ? AnyShapeStyle(theme.colors[.surface(.card)]) : AnyShapeStyle(.regularMaterial),
                        in: Capsule())
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text(label))

            Picker(selection: $selection) {
                ForEach(options, id: \.self) { option in Text(title(option)).tag(option) }
            } label: {
                Text(label)
            }
            .pickerStyle(.menu)
            .frame(minHeight: metrics.target)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}
