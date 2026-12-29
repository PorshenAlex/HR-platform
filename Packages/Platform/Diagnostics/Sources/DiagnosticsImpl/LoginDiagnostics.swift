import AuthorizationAPI
import DiagnosticsAPI
import Foundation
import MetricsKitAPI
import OSLog
import StorageKitAPI

@MainActor
public final class LoginDiagnostics: LoginReporting {
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Pulse", category: "login")
    private let preferences: any PreferencesStoring
    private let metrics: any MetricsService

    public nonisolated static let eventNames: Set<String> = [
        "start", "verification", "success", "reset",
        "failure.identity", "failure.offline", "failure.accessDenied", "failure.updateRequired",
        "failure.configuration", "failure.invalidResponse", "failure.unavailable"
    ]
    private var start: ContinuousClock.Instant?

    public init(preferences: any PreferencesStoring, metrics: any MetricsService) {
        self.preferences = preferences
        self.metrics = metrics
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
        let metric = MetricEvent(name: name, elapsedMs: Int(ms))
        Task { await metrics.record(metric) }
    }

    public nonisolated static func localDelivery(journal: any LoginJournal) -> MetricDelivery {
        { batch in
            guard batch.allSatisfy({ eventNames.contains($0.name) && $0.elapsedMs >= 0 }) else {
                throw DeliveryError.rejected
            }
            for event in batch {
                do {
                    try await journal.append(LoginJournalEntry(event: event.name, elapsedMs: Int64(event.elapsedMs)))
                } catch {
                    Logger(subsystem: Bundle.main.bundleIdentifier ?? "Pulse", category: "login")
                        .error("Diagnostic file unavailable")
                    throw DeliveryError.rejected
                }
            }
        }
    }
}
