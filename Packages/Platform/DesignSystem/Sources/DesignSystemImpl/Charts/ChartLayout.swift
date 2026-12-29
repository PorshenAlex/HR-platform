import DesignSystemAPI

extension PulseChart {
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
