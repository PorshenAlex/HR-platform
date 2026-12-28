import AuthorizationAPI
import Observation
import StorageKit

@MainActor @Observable
final class Platform {
    let authorization: any Authorizing
    let preferences: Preferences
    let diagnosticFile: DiagnosticFile
    private var backgrounded: ContinuousClock.Instant?

    #if DEBUG
    private(set) var settings: DebugSettings
    #endif

    init(authorization: any Authorizing, preferences: Preferences, diagnosticFile: DiagnosticFile) {
        self.authorization = authorization
        self.preferences = preferences
        self.diagnosticFile = diagnosticFile
        #if DEBUG
        self.settings = preferences.debugSettings
        #endif
    }

    #if DEBUG
    func apply(_ value: DebugSettings, logEnabled: Bool) {
        preferences.saveDebugSettings(value)
        preferences.set(logEnabled, for: .diagnosticFile)
        settings = value
    }
    #endif

    func didEnterBackground() {
        backgrounded = .now
    }

    func willEnterForeground() {
        defer { backgrounded = nil }
        #if DEBUG
        let delay = settings.lockDelay.rawValue
        #else
        let delay = 600
        #endif
        guard let backgrounded, backgrounded.duration(to: .now) >= .seconds(delay) else { return }
        switch authorization.state {
        case .signedIn, .verifying: authorization.reset()
        default: break
        }
    }
}
