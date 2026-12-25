import AuthorizationAPI
import Foundation
import OSLog
import StorageKit

@MainActor
public final class LoginDiagnostics: LoginReporting {
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Pulse", category: "login")
    private let preferences: Preferences
    private let file: DiagnosticFile
    private var start: ContinuousClock.Instant?

    public init(preferences: Preferences, file: DiagnosticFile = DiagnosticFile()) {
        self.preferences = preferences
        self.file = file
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
        let entry = Entry(event: name, elapsedMs: ms)
        Task {
            do {
                try await file.append(JSONEncoder().encode(entry))
            } catch {
                logger.error("Diagnostic file unavailable")
            }
        }
    }

    private struct Entry: Encodable {
        let event: String
        let elapsedMs: Int64
    }
}
