import AuthorizationAPI
import DiagnosticsAPI
import Foundation
import OSLog
import StorageKitAPI

@MainActor
public final class LoginDiagnostics: LoginReporting {
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Pulse", category: "login")
    private let preferences: any PreferencesStoring
    private let journal: any LoginJournal
    private var start: ContinuousClock.Instant?

    public init(preferences: any PreferencesStoring, journal: any LoginJournal) {
        self.preferences = preferences
        self.journal = journal
    }

    public func record(_ event: LoginEvent) {
        let name: String
        switch event {
        case .started:
            name = "start"
            start = .now
        case .verifying: name = "verification"
        case .authorized: name = "success"
        case .reset: name = "reset"
        case .failed(let reason): name = "failure.\(reason.rawValue)"
        }
        let duration = (start?.duration(to: .now) ?? .zero).components
        let ms = duration.seconds * 1000 + duration.attoseconds / 1_000_000_000_000_000
        logger.info("login \(name, privacy: .public) elapsedMs=\(ms, privacy: .public)")
        guard preferences.isEnabled(.diagnosticFile) else { return }
        let entry = LoginJournalEntry(event: name, elapsedMs: ms)
        Task {
            do {
                try await journal.append(entry)
            } catch {
                logger.error("Diagnostic file unavailable")
            }
        }
    }
}
