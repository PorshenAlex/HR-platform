import Foundation

public struct AppVersion: Sendable, Hashable, Comparable, CustomStringConvertible {
    public let components: [Int]

    public let rawValue: String

    public init?(_ rawValue: String) {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let numericPart = trimmed.prefix { $0 != "-" && $0 != "+" }
        guard !numericPart.isEmpty else { return nil }

        var components: [Int] = []
        for part in numericPart.split(separator: ".", omittingEmptySubsequences: false) {
            guard !part.isEmpty, part.allSatisfy(\.isASCII), part.allSatisfy(\.isNumber), let value = Int(part) else {
                return nil
            }
            components.append(value)
        }

        self.components = components
        self.rawValue = String(numericPart)
    }

    public var description: String { rawValue }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        let count = max(lhs.components.count, rhs.components.count)
        for index in 0..<count {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right { return left < right }
        }
        return false
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        !(lhs < rhs) && !(rhs < lhs)
    }

    public func hash(into hasher: inout Hasher) {
        var normalized = components
        while normalized.count > 1, normalized.last == 0 {
            normalized.removeLast()
        }
        hasher.combine(normalized)
    }
}

public extension AppVersion {
    static func current(bundle: Bundle = .main) -> AppVersion? {
        current(infoDictionary: bundle.infoDictionary)
    }

    static func current(infoDictionary: [String: Any]?) -> AppVersion? {
        guard let raw = infoDictionary?["CFBundleShortVersionString"] as? String else {
            return nil
        }
        return AppVersion(raw)
    }
}
