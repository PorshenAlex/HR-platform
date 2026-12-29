import CryptoKit
import FilesAPI
import Foundation

/// One owner per directory and scope. The directory contains only disposable image bytes.
public actor ImageDiskCache: ImageDiskCaching {
    private struct Entry {
        let url: URL
        let written: Date
        let size: Int
        var accessed: Date
    }

    private let directory: URL
    private let limit: Int
    private let ttl: TimeInterval
    private let now: @Sendable () -> Date
    private var entries: [String: Entry] = [:]
    private var loaded = false

    public init(
        scope: String, directory: URL = .cachesDirectory,
        byteLimit: Int = 64 * 1024 * 1024, ttl: TimeInterval = 7 * 86_400,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        precondition(directory.isFileURL && !scope.isEmpty && ttl.isFinite && ttl > 0)
        self.directory = directory.appending(path: "images-v1-" + Self.digest(scope), directoryHint: .isDirectory)
        self.limit = max(0, byteLimit)
        self.ttl = ttl
        self.now = now
    }

    public func data(for request: ImageRequest, limit: Int) throws -> Data? {
        try prepare()
        let id = key(request)
        guard let entry = entries[id] else { return nil }
        guard valid(entry), entry.size <= limit, let bytes = try? Data(contentsOf: entry.url),
              bytes.count == entry.size else {
            try discard(id)
            return nil
        }
        entries[id]?.accessed = now()
        return bytes
    }

    public func store(_ data: Data, for request: ImageRequest) throws {
        try Task.checkCancellation()
        try prepare()
        let id = key(request)
        try discard(id)
        guard !data.isEmpty, data.count <= limit else { return }
        try trim(to: limit - data.count)
        let date = now()
        let url = directory.appending(path: "\(id)_\(date.timeIntervalSince1970).img")
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        entries[id] = Entry(url: url, written: date, size: data.count, accessed: date)
    }

    public func usage() throws -> Int {
        try prepare()
        try trim(to: limit)
        return entries.values.reduce(0) { $0 + $1.size }
    }

    public func clear() throws {
        loaded = false
        entries.removeAll()
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    private func prepare() throws {
        let manager = FileManager.default
        if !manager.fileExists(atPath: directory.path) {
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
            entries.removeAll()
            loaded = true
        }
        guard try directory.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
            throw CocoaError(.fileReadNoPermission)
        }
        guard !loaded else { return }
        entries.removeAll()
        let keys: Set<URLResourceKey> = [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey]
        for url in try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys)) {
            let parts = url.deletingPathExtension().lastPathComponent.split(separator: "_")
            let info = try url.resourceValues(forKeys: keys)
            guard info.isRegularFile == true, info.isSymbolicLink != true, url.pathExtension == "img",
                  parts.count == 2, let seconds = Double(parts[1]), seconds.isFinite,
                  let bytes = info.fileSize else { continue }
            let date = Date(timeIntervalSince1970: seconds)
            let id = String(parts[0])
            if let old = entries[id], old.written > date {
                try manager.removeItem(at: url)
                continue
            }
            try discard(id)
            entries[id] = Entry(url: url, written: date, size: bytes, accessed: date)
        }
        try trim(to: limit)
        loaded = true
    }

    private func valid(_ entry: Entry) -> Bool {
        (0..<ttl).contains(now().timeIntervalSince(entry.written))
            && FileManager.default.fileExists(atPath: entry.url.path)
    }

    private func trim(to budget: Int) throws {
        for (id, entry) in entries where !valid(entry) { try discard(id) }
        var bytes = entries.values.reduce(0) { $0 + $1.size }
        guard bytes > budget else { return }
        for (id, entry) in entries.sorted(by: { $0.value.accessed < $1.value.accessed }) {
            try discard(id)
            bytes -= entry.size
            if bytes <= budget { break }
        }
    }

    private func discard(_ id: String) throws {
        guard let entry = entries[id] else { return }
        if FileManager.default.fileExists(atPath: entry.url.path) {
            try FileManager.default.removeItem(at: entry.url)
        }
        entries[id] = nil
    }

    private func key(_ request: ImageRequest) -> String {
        Self.digest("\(request.maxPixelSize):\(request.id)")
    }

    private static func digest(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
