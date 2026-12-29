import DiagnosticsAPI
import Foundation
import ObservationAPI

/// A bounded file in Caches. It is disposable, scoped to this app and never backed up.
public actor DiagnosticFile: LoginJournal {
    private let file: URL
    private let rotation: LogRotationPolicy
    #if DEBUG
    private let archiver: (any LogArchiving)?
    #endif

    public init(
        directory: URL = .cachesDirectory,
        maxBytes: Int = 64 * 1024,
        maxIdleTime: TimeInterval? = nil,
        archiver: (any LogArchiving)? = nil
    ) {
        file = directory.appending(path: "pulse-events.jsonl")
        rotation = LogRotationPolicy(maxBytes: maxBytes, maxIdleTime: maxIdleTime)
        #if DEBUG
        self.archiver = archiver
        #endif
    }

    public func append(_ entry: LoginJournalEntry) throws {
        let event = try JSONEncoder().encode(entry)
        guard event.count < rotation.maxBytes else { return }
        var data = try contents(appending: event.count + 1)
        data.append(event)
        data.append(0x0A)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
    }

    private func contents(appending count: Int = 0) throws -> Data {
        do {
            let metadata = try file.resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey])
            if rotation.shouldRotate(
                bytes: metadata.fileSize ?? 0, appending: count, modified: metadata.contentModificationDate
            ) {
                if count == 0 { try FileManager.default.removeItem(at: file) }
                return Data()
            }
            return try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return Data()
        } catch CocoaError.fileNoSuchFile {
            return Data()
        }
    }

    #if DEBUG
    public func read() throws -> [LoginJournalEntry] {
        let decoder = JSONDecoder()
        return try contents().split(separator: 0x0A).reversed().compactMap {
            try? decoder.decode(LoginJournalEntry.self, from: Data($0))
        }
    }

    public func exportArchive() async throws -> Data {
        guard let archiver else { throw CocoaError(.featureUnsupported) }
        let entries = try read().reversed().filter {
            LoginDiagnostics.eventNames.contains($0.event) && $0.elapsedMs >= 0
        }
        return try await archiver.archive(entries)
    }

    public func clear() throws {
        do {
            try FileManager.default.removeItem(at: file)
        } catch CocoaError.fileNoSuchFile {
            return
        }
    }
    #endif
}
