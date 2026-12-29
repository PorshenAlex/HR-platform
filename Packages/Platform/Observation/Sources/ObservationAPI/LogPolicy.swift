import Foundation

/// A single active journal, rotated at the size limit or after a period of inactivity.
public struct LogRotationPolicy: Sendable {
    public let maxBytes: Int
    public let maxIdleTime: TimeInterval?

    public init(maxBytes: Int, maxIdleTime: TimeInterval? = nil) {
        self.maxBytes = max(0, maxBytes)
        self.maxIdleTime = maxIdleTime
    }

    public func shouldRotate(
        bytes: Int, appending count: Int = 0, modified: Date? = nil, now: Date = Date()
    ) -> Bool {
        guard bytes >= 0, count >= 0, count <= maxBytes, bytes <= maxBytes - count else { return true }
        guard let maxIdleTime, let modified else { return false }
        return now.timeIntervalSince(modified) >= maxIdleTime
    }
}

public enum LogArchiveError: Error, Sendable {
    case empty, tooLarge
}

/// Clients supply only records they have selected for export.
public protocol LogArchiving: Sendable {
    func archive<Record: Encodable & Sendable>(_ records: [Record]) async throws -> Data
}
