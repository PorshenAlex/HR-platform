import SwiftUI

public enum PulsePalette {
    public static let accent = Color(red: 0.02, green: 0.44, blue: 0.34)

    public static func background(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.04, green: 0.09, blue: 0.09)
                        : Color(red: 0.97, green: 0.99, blue: 0.98)
    }
}

public struct PulseWordmark: View {
    public init() {}

    public var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 27, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(PulsePalette.accent.gradient, in: RoundedRectangle(cornerRadius: 15))
            Text("Пульс")
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .tracking(-1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Пульс")
    }
}

public struct PulseRibbon: View {
    public init() {}

    public var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let gradient = Gradient(colors: [
                Color(red: 0.07, green: 0.55, blue: 0.84),
                Color(red: 0.02, green: 0.72, blue: 0.61),
                Color(red: 0.03, green: 0.64, blue: 0.41),
                Color(red: 0.64, green: 0.86, blue: 0.16)
            ])
            let shading = GraphicsContext.Shading.linearGradient(
                gradient, startPoint: .zero, endPoint: CGPoint(x: w, y: 0)
            )
            for step in 0...84 {
                let t = CGFloat(step) / 84
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h * (0.53 - 0.28 * t)))
                path.addCurve(
                    to: CGPoint(x: w * (0.32 + t * 0.15), y: h * (0.22 - 0.15 * t)),
                    control1: CGPoint(x: w * 0.19, y: h * (0.26 + 0.92 * t)),
                    control2: CGPoint(x: w * (0.21 + t * 0.15), y: h * (0.22 - 0.15 * t))
                )
                path.addCurve(
                    to: CGPoint(x: w * (0.55 + t * 0.14), y: h * (0.93 - 0.19 * t)),
                    control1: CGPoint(x: w * (0.42 + t * 0.15), y: h * (0.22 - 0.15 * t)),
                    control2: CGPoint(x: w * (0.44 + t * 0.14), y: h * (0.93 - 0.19 * t))
                )
                path.addCurve(
                    to: CGPoint(x: w, y: h * (0.43 + 0.22 * t)),
                    control1: CGPoint(x: w * (0.72 + t * 0.09), y: h * (0.93 - 0.19 * t)),
                    control2: CGPoint(x: w * 0.78, y: h * (-0.30 + 1.10 * t))
                )
                context.opacity = 0.43 + Double(t) * 0.46
                context.stroke(path, with: shading, lineWidth: max(0.65, w / 850))
            }
        }
        .accessibilityHidden(true)
    }
}

public struct PulsePrimaryButton: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(PulsePalette.accent, in: RoundedRectangle(cornerRadius: 18))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
