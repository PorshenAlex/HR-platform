import Foundation
import ObservationAPI

/// Produces one JSONL file in memory. No temporary files or network operations.
public struct LogArchiver: LogArchiving {
    private let limit: Int

    public init(maxBytes: Int = 1_048_576) {
        limit = min(max(0, maxBytes), 16 * 1_048_576)
    }

    public func archive<Record: Encodable & Sendable>(_ records: [Record]) async throws -> Data {
        guard !records.isEmpty else { throw LogArchiveError.empty }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        var data = Data()
        for record in records {
            try Task.checkCancellation()
            let line = try encoder.encode(record)
            guard line.count < limit - data.count else { throw LogArchiveError.tooLarge }
            data.append(line)
            data.append(0x0A)
        }
        return ZIPWriter().archive(data)
    }
}
