import DesignSystemCore
import Foundation

/// Текст значения задаёт продукт, включая единицы, точность и локаль.
public struct PulseDatum: Sendable {
    public struct Reference: Sendable {
        public let label: String
        public let value: Double
        public let text: String

        public init(_ label: String, value: Double, text: String) {
            self.label = label
            self.value = value
            self.text = text
        }
    }

    public let label: String
    public let value: Double
    public let text: String
    public let reference: Reference?
    public let series: PulseColor.Series?

    public init(_ label: String, value: Double, text: String, reference: Reference? = nil,
                series: PulseColor.Series? = nil) {
        self.label = label
        self.value = value
        self.text = text
        self.reference = reference
        self.series = series
    }

    public var spokenValue: String {
        guard let reference else { return text }
        return "\(text), \(reference.label) \(reference.text)"
    }
}

public enum PulseChart: Sendable {
    case bars([PulseDatum], maximum: Double? = nil)
    case columns([PulseDatum])
    case rings([PulseDatum])
    case share(PulseDatum)
    case stack([PulseDatum])
    case donut([PulseDatum])
    case trend([PulseDatum])
    case radar([PulseDatum], maximum: Double)

    public var rows: [PulseDatum] {
        switch self {
        case .share(let item): [item]
        case .bars(let items, _), .columns(let items), .rings(let items), .stack(let items),
             .donut(let items), .trend(let items), .radar(let items, _): items
        }
    }

    /// Не рисуем отсутствующее измерение как ноль и не пересчитываем доли неполного набора.
    public var isValid: Bool {
        let items = rows
        guard !items.isEmpty else { return false }
        let values = items.map(\.value) + items.compactMap(\.reference?.value)
        guard values.allSatisfy(\.isFinite) else { return false }
        if case .trend = self { return true }
        guard values.allSatisfy({ $0 >= 0 }) else { return false }
        let peak = values.max() ?? 0
        switch self {
        case .bars(_, let maximum):
            return maximum.map { $0.isFinite && $0 > 0 && peak <= $0 } ?? true
        case .rings, .share: return peak <= 1
        case .radar(_, let maximum):
            return items.count >= 3 && maximum.isFinite && maximum > 0 && peak <= maximum
        case .stack, .donut: return items.contains { $0.value > 0 }
        case .columns, .trend: return true
        }
    }

    var ceiling: Double {
        switch self {
        case .bars(_, .some(let maximum)), .radar(_, let maximum): return maximum
        case .rings, .share: return 1
        default:
            let peak = rows.map { max($0.value, $0.reference?.value ?? 0) }.max() ?? 0
            return peak > 0 ? peak : 1
        }
    }

    /// Нормируем дважды, чтобы сумма больших конечных значений не переполнилась.
    var portions: [Double] {
        let values = rows.map(\.value)
        guard let peak = values.max(), peak > 0 else { return [] }
        let scaled = values.map { $0 / peak }
        let sum = scaled.reduce(0, +)
        return scaled.map { $0 / sum }
    }

    func series(at index: Int) -> PulseColor.Series {
        if let explicit = rows[index].series { return explicit }
        switch self {
        case .stack, .donut, .rings:
            let palette: [PulseColor.Series] = [.main, .second, .third, .reference, .marker]
            return palette[index % palette.count]
        default: return .main
        }
    }
}
