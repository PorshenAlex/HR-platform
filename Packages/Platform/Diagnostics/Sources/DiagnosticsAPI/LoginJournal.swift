import Foundation

public struct LoginJournalEntry: Codable, Equatable, Sendable {
    public let event: String
    public let elapsedMs: Int64

    public init(event: String, elapsedMs: Int64) {
        self.event = event
        self.elapsedMs = elapsedMs
    }
}

public protocol LoginJournal: Actor {
    func append(_ entry: LoginJournalEntry) throws

    #if DEBUG
    /// Returns the most recent events first.
    func read() throws -> [LoginJournalEntry]
    func clear() throws
    func exportArchive() async throws -> Data
    #endif
}
