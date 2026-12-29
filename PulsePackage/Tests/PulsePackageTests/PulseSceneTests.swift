#if DEBUG
import AuthorizationAPI
import DevSupportAPI
import DiagnosticsImpl
import Foundation
import Observation
import PulseAPI
@testable import PulseImpl
import Testing

@MainActor @Observable
private final class TestAuthorization: Authorizing {
    let mode = AuthorizationMode.standard
    var state: LoginState = .signedOut
    var lastURL: URL?

    func signIn() { state = .authenticating }
    func reset() { state = .signedOut }
    func handle(_ url: URL) -> Bool {
        lastURL = url
        return url.scheme == "pulse"
    }
}

@MainActor @Observable
private final class TestConfiguration: DebugConfiguring {
    var settings = DebugSettings()
    var logEnabled = false

    func apply(_ value: DebugSettings, logEnabled: Bool) {
        settings = value
        self.logEnabled = logEnabled
    }
}

@MainActor
struct PulseSceneTests {
    @Test func forwardsIncomingURLsToTheActiveProvider() throws {
        let login = TestAuthorization()
        let scene: any PulseScene = Platform(authorization: login, debug: TestConfiguration(), journal: DiagnosticFile())
        let callback = try #require(URL(string: "pulse://callback"))
        #expect(scene.handle(callback))
        #expect(login.lastURL == callback)
        #expect(!scene.handle(URL(filePath: "/other")))
    }

    @Test func routesOnlyWhileSignedInAndClearsOnTimeout() throws {
        let login = TestAuthorization()
        let debug = TestConfiguration()
        debug.settings.lockDelay = .immediately
        let scene = Platform(authorization: login, debug: debug, journal: DiagnosticFile())
        let link = try #require(URL(string: "pulse-demo://about"))
        #expect(!scene.handle(link))
        login.state = .signedIn(Session(personID: "a", tenant: "b"))
        #expect(scene.handle(link))
        #expect(login.lastURL == link)
        #expect(scene.router.path == [.about])
        scene.didEnterBackground()
        scene.willEnterForeground()
        #expect(scene.router.path.isEmpty)
    }

    @Test func resetsOnlyActiveSessionsAfterBackgrounding() {
        let login = TestAuthorization()
        let debug = TestConfiguration()
        let scene: any PulseScene = Platform(authorization: login, debug: debug, journal: DiagnosticFile())
        let session = LoginState.signedIn(Session(personID: "user", tenant: "tenant"))
        login.state = session
        scene.didEnterBackground()
        scene.willEnterForeground()
        #expect(login.state == session)

        debug.settings.lockDelay = .immediately
        scene.willEnterForeground()
        #expect(login.state == session)
        for state in [session, .verifying] {
            login.state = state
            scene.didEnterBackground()
            scene.willEnterForeground()
            #expect(login.state == .signedOut)
        }
        login.signIn()
        scene.didEnterBackground()
        scene.willEnterForeground()
        #expect(login.state == .authenticating)
    }
}
#endif
