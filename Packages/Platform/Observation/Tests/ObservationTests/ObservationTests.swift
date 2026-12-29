import Foundation
import ObservationAPI
import ObservationImpl
import Testing

struct ObservationTests {
    @Test func limitsIncludeNewlineAndRespectAge() {
        let policy = LogRotationPolicy(maxBytes: 100, maxIdleTime: 60)
        let now = Date()
        #expect(!policy.shouldRotate(bytes: 60, appending: 40))
        #expect(policy.shouldRotate(bytes: 60, appending: 41))
        #expect(policy.shouldRotate(bytes: 1, modified: now.addingTimeInterval(-60), now: now))
        #expect(!policy.shouldRotate(bytes: 1, modified: now.addingTimeInterval(-59), now: now))
    }

    @Test func storedEntryHasValidFileNameAndJSONLines() async throws {
        let data = try await LogArchiver().archive([1, 2])
        #expect(data.prefix(4) == Data([0x50, 0x4b, 3, 4]))
        #expect(data[8] == 0)
        #expect(String(decoding: data[30..<46], as: UTF8.self) == "events.jsonl1\n2\n")
        #expect(data.suffix(22).prefix(4) == Data([0x50, 0x4b, 5, 6]))
    }

    @Test func compressedRecordsRoundTrip() async throws {
        let lines = Array(repeating: ["load": 20], count: 100)
        let data = try await LogArchiver().archive(lines)
        #expect(data[8] == 8)
        let size = data[18..<22].reversed().reduce(0) { ($0 << 8) + Int($1) }
        let payload = data.subdata(in: 42..<(42 + size))
        let uncompressed = try (payload as NSData).decompressed(using: .zlib) as Data
        let restored = try uncompressed.split(separator: 10).map {
            try JSONDecoder().decode([String: Int].self, from: Data($0))
        }
        #expect(restored == lines)
    }

    @Test func emptyAndOversizeAreRejected() async {
        let writer = LogArchiver(maxBytes: 2)
        await #expect(throws: LogArchiveError.empty) { try await writer.archive([Int]()) }
        await #expect(throws: LogArchiveError.tooLarge) { try await writer.archive([42]) }
    }
}
