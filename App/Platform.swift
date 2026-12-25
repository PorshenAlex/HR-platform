import AuthorizationAPI
import AuthorizationImpl
import Diagnostics
import Foundation
import NetworkKit
import Observation
import SecurityKit
import StorageKit
import UIKit

@MainActor @Observable
final class Platform {
    let build: AppBuild
    let preferences: Preferences
    let diagnosticFile: DiagnosticFile
    private let bundle: Bundle
    private var live: AuthorizationCoordinator
    private(set) var coordinator: AuthorizationCoordinator
    private var backgrounded: ContinuousClock.Instant?

    #if DEBUG
    private(set) var settings: DebugSettings
    private(set) var startedAuthorization: DebugSettings.Authorization?
    var needsRestart: Bool {
        guard let startedAuthorization else { return false }
        return startedAuthorization != settings.authorization
    }
    #endif

    init(bundle: Bundle = .main) {
        self.bundle = bundle
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let build = AppBuild(appID: bundle.setting(isPad ? "PadApplicationId" : "ApplicationId"),
                             version: bundle.setting("CFBundleShortVersionString"),
                             build: bundle.setting("CFBundleVersion"))
        self.build = build
        #if DEBUG
        let (preferences, diagnosticFile) = Self.debugStorage()
        let settings = preferences.debugSettings
        self.settings = settings
        let environment = settings.authorization.environment
        let passwordless = settings.authorization.passwordless
        #else
        let preferences = Preferences()
        let diagnosticFile = DiagnosticFile()
        let environment = SecurityKit.Environment.production
        let passwordless = false
        #endif
        self.diagnosticFile = diagnosticFile
        self.preferences = preferences
        let login = Self.makeLogin(bundle: bundle, build: build, environment: environment,
                                   passwordless: passwordless, preferences: preferences, file: diagnosticFile)
        live = login
        coordinator = login
    }

    private static func makeLogin(
        bundle: Bundle, build: AppBuild, environment: SecurityKit.Environment,
        passwordless: Bool, preferences: Preferences, file: DiagnosticFile
    ) -> AuthorizationCoordinator {
        let group = bundle.setting("AuthGroupId")
        let identity = CerberIdentity(environment: environment, group: group.isEmpty ? nil : group,
                                      passwordless: passwordless)
        let policy = HostPolicy(apiHost: environment.host, identityHosts: Set(
            bundle.setting("IdPHosts").split(separator: " ").map(String.init)
        ))
        let assertion = ClientAssertion(keyID: bundle.setting("SigningKeyID"),
                                        keyTag: bundle.setting("SigningKeyTag"))
        return AuthorizationCoordinator(
            identity: identity,
            reporting: LoginDiagnostics(preferences: preferences, file: file)
        ) {
            let client = SessionClient(policy: policy, identity: CerberClientIdentity())
            return LaunchpadVerifier(host: environment.host, build: build, client: client) {
                try assertion.make(appID: build.appID, version: build.version, build: build.build)
            }
        }
    }

    func signIn() {
        #if DEBUG
        guard !needsRestart else { return }
        startedAuthorization = settings.authorization
        #endif
        coordinator = live
        live.signIn()
    }

    #if DEBUG
    // Keep UI tests isolated from the developer's settings across app launches.
    private static func debugStorage() -> (Preferences, DiagnosticFile) {
        #if targetEnvironment(simulator)
        if let id = ProcessInfo.processInfo.environment["PULSE_UI_TEST_ID"],
           let uuid = UUID(uuidString: id),
           let defaults = UserDefaults(suiteName: "pulse.tests." + uuid.uuidString) {
            let directory = URL.temporaryDirectory.appending(path: uuid.uuidString)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return (Preferences(defaults: defaults), DiagnosticFile(directory: directory))
        }
        #endif
        return (Preferences(), DiagnosticFile())
    }

    func apply(_ value: DebugSettings, logEnabled: Bool) {
        let changedAuth = value.authorization != settings.authorization
        preferences.saveDebugSettings(value)
        preferences.set(logEnabled, for: .diagnosticFile)
        settings = value
        guard changedAuth else { return }

        // A running Cerber instance owns its window and credentials for the entire process.
        // Never send them to a different API host after an in-app change.
        resetSession()
        guard startedAuthorization == nil else { return }
        live = Self.makeLogin(bundle: bundle, build: build, environment: value.authorization.environment,
                              passwordless: value.authorization.passwordless,
                              preferences: preferences, file: diagnosticFile)
        coordinator = live
    }

    func resetSession() {
        coordinator.reset()
        if coordinator !== live { live.reset() }
        coordinator = live
    }

    var isDemo: Bool { coordinator !== live }
    #endif

    #if DEBUG && targetEnvironment(simulator)
    func demoSignIn() {
        let scenario = ProcessInfo.processInfo.arguments.contains("-DemoDenied")
            ? .denied : settings.scenario
        coordinator = Demo.makeCoordinator(scenario: scenario, preferences: preferences, file: diagnosticFile)
        coordinator.signIn()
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
        switch coordinator.state {
        case .signedIn, .verifying: coordinator.reset()
        default: break
        }
    }
}

private extension Bundle {
    func setting(_ key: String) -> String {
        object(forInfoDictionaryKey: key) as? String ?? ""
    }
}

#if DEBUG
extension DebugSettings.Authorization {
    var environment: SecurityKit.Environment {
        switch (stand, vpn) {
        case (.ift, false): .ift
        case (.ift, true): .iftVPN
        case (.dev, false): .dev
        case (.dev, true): .devVPN
        case (.uat, false): .uat
        case (.uat, true): .uatVPN
        }
    }
}
#endif
