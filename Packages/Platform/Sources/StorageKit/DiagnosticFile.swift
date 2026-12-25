import Foundation

/// A bounded file in Caches. It is disposable, scoped to this app and never backed up.
public actor DiagnosticFile {
    private let file: URL
    private let maxBytes: Int

    public init(directory: URL = .cachesDirectory, maxBytes: Int = 64 * 1024) {
        self.file = directory.appending(path: "pulse-events.jsonl")
        self.maxBytes = maxBytes
    }

    public func append(_ event: Data) throws {
        guard event.count < maxBytes else { return }
        var data = (try? Data(contentsOf: file)) ?? Data()
        if data.count + event.count + 1 > maxBytes { data.removeAll() }
        data.append(event)
        data.append(0x0A)
        try data.write(to: file, options: [.atomic, .completeFileProtection])
    }

    #if DEBUG
    public func read() throws -> Data {
        do {
            return try Data(contentsOf: file)
        } catch CocoaError.fileReadNoSuchFile {
            return Data()
        }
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
