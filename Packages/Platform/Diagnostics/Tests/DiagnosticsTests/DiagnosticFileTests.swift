import DiagnosticsAPI
import DiagnosticsImpl
import Foundation
import MetricsKitAPI
import ObservationAPI
import Testing

struct DiagnosticFileTests {
    #if DEBUG
    @Test func exportUsesOnlyKnownEventsInChronologicalOrder() async throws {
        struct Plain: LogArchiving {
            func archive<Record: Encodable & Sendable>(_ records: [Record]) async throws -> Data {
                try JSONEncoder().encode(records)
            }
        }
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = DiagnosticFile(directory: root, archiver: Plain())
        try await file.append(.init(event: "start", elapsedMs: 0))
        try await file.append(.init(event: "unexpected", elapsedMs: 1))
        try await file.append(.init(event: "success", elapsedMs: -1))
        try await file.append(.init(event: "success", elapsedMs: 20))
        let data = try await file.exportArchive()
        let events = try JSONDecoder().decode([LoginJournalEntry].self, from: data)
        #expect(events.map(\.event) == ["start", "success"])
    }

    @Test func deliveryValidatesEntireBatchBeforeWriting() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = DiagnosticFile(directory: root)
        let deliver = LoginDiagnostics.localDelivery(journal: file)
        let success = MetricEvent(name: "success", elapsedMs: 42)
        await #expect(throws: DeliveryError.self) {
            try await deliver([success, MetricEvent(name: "unregistered", elapsedMs: 1)])
        }
        #expect(try await file.read().isEmpty)
        try await deliver([success])
        #expect(try await file.read() == [LoginJournalEntry(event: "success", elapsedMs: 42)])
    }

    @Test func canReadAndClearJournal() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file: any LoginJournal = DiagnosticFile(directory: root)
        #expect(try await file.read().isEmpty)
        let legacy = #"{"event":"start","elapsedMs":0}"# + "\ninvalid\n"
        try Data(legacy.utf8).write(to: root.appending(path: "pulse-events.jsonl"))
        let success = LoginJournalEntry(event: "success", elapsedMs: 123)
        try await file.append(success)
        #expect(try await file.read() == [success, LoginJournalEntry(event: "start", elapsedMs: 0)])
        try await file.clear()
        try await file.clear()
        #expect(try await file.read().isEmpty)
    }
    #endif

    @Test func journalRotatesAndRetainsOnlyCompleteEvents() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let file = DiagnosticFile(directory: root, maxBytes: 48)
        let success = LoginJournalEntry(event: "success", elapsedMs: 42)
        try await file.append(LoginJournalEntry(event: "start", elapsedMs: 0))
        try await file.append(success)
        try await file.append(LoginJournalEntry(event: String(repeating: "x", count: 64), elapsedMs: 0))
        let data = try Data(contentsOf: root.appending(path: "pulse-events.jsonl"))
        #expect(data.last == 0x0A)
        #expect(data.split(separator: 0x0A).count == 1)
        #expect(try JSONDecoder().decode(LoginJournalEntry.self, from: data) == success)
    }
}
