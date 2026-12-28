import AuthorizationAPI
import AuthorizationImpl
import DemoAuthorization
import Foundation
import Testing

@MainActor
private final class Identity: IdentityProvider, LoginReporting {
    var isUnlocked = false
    var onEvent: ((IdentityEvent) -> Void)?
    var started = 0
    var succeeded = 0

    func record(_ event: LoginEvent) {
        if case .authorized = event { succeeded += 1 }
    }
    func start() { started += 1 }
    func handle(_ url: URL) -> Bool { true }
}

private struct Verifier: SessionVerifying {
    var failure: LoginFailure?
    func verify() async throws -> Session {
        if let failure { throw failure }
        return Session(personID: "user", tenant: "tenant")
    }
    func invalidate() {}
}

// A transport that returns a response even after cancellation.
private struct DeferredVerifier: SessionVerifying {
    let responses: AsyncStream<CheckedContinuation<Session, Never>>.Continuation
    func verify() async throws -> Session {
        await withCheckedContinuation { pending in
            responses.yield(pending)
        }
    }
    func invalidate() {}
}

@MainActor
struct CoordinatorTests {
    private func waitForResult(_ login: any Authorizing) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while login.state == .verifying, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(5))
        }
        try #require(login.state != .verifying)
    }

    @Test func demoCreatesOnlyALocalSession() async throws {
        let reporter = Identity()
        let login = DemoAuthorization.make(reporting: reporter)
        #expect(login.mode == .demo)
        #expect(login.state == .signedOut)
        #expect(!login.handle(URL(filePath: "/callback")))
        login.signIn()
        login.signIn()
        try await waitForResult(login)
        #expect(login.state == .signedIn(Session(personID: "demo", tenant: "demo")))
        #expect(reporter.succeeded == 1)
        login.reset()
        #expect(login.state == .signedOut)
    }

    @Test(arguments: [LoginFailure.accessDenied, .offline, .updateRequired])
    func demoReadsScenarioOnEachAttempt(_ failure: LoginFailure) async throws {
        let reporter = Identity()
        var attempts = 0
        let login = DemoAuthorization.make(reporting: reporter) {
            attempts += 1
            return attempts == 1 ? failure : nil
        }
        login.signIn()
        try await waitForResult(login)
        #expect(login.state == .failed(failure))
        #expect(reporter.succeeded == 0)
        login.signIn()
        try await waitForResult(login)
        #expect(attempts == 2)
        #expect(reporter.succeeded == 1)
    }

    @Test func injectedProviderKeepsItsOwnAccessDecision() async throws {
        let identity = Identity()
        let login: any Authorizing = AuthorizationCoordinator(
            mode: .standard, identity: identity, reporting: identity
        ) {
            Verifier(failure: .accessDenied)
        }
        #expect(login.mode == .standard)
        login.signIn()
        #expect(login.handle(URL(filePath: "/callback")))
        identity.onEvent?(.authenticated)
        try await waitForResult(login)
        #expect(login.state == .failed(.accessDenied))
        #expect(identity.succeeded == 0)
    }

    @Test func loginIsSingleFlightAndRetryable() {
        let identity = Identity()
        let login = AuthorizationCoordinator(mode: .standard, identity: identity, reporting: identity) { Verifier() }
        login.signIn()
        login.signIn()
        #expect(identity.started == 1)
        identity.onEvent?(.wipe)
        #expect(login.state == .authenticating)
        identity.onEvent?(.failed)
        #expect(login.state == .failed(.identity))
        identity.onEvent?(.authenticated)
        #expect(login.state == .failed(.identity))
        login.signIn()
        #expect(identity.started == 2)
    }

    @Test func verifiesOnceAndResetsWhenUserChanges() async throws {
        let identity = Identity()
        let login = AuthorizationCoordinator(mode: .standard, identity: identity, reporting: identity) { Verifier() }
        login.signIn()
        identity.onEvent?(.authenticated)
        identity.onEvent?(.authenticated)
        #expect(login.state == .verifying)
        try await waitForResult(login)
        #expect(login.state == .signedIn(Session(personID: "user", tenant: "tenant")))
        #expect(identity.succeeded == 1)
        identity.onEvent?(.userChanged)
        #expect(login.state == .signedOut)
    }

    @Test func retriesOnlyVerificationWhileIdentityRemainsUnlocked() async throws {
        let identity = Identity()
        var attempts = 0
        let login = AuthorizationCoordinator(mode: .standard, identity: identity, reporting: identity) {
            attempts += 1
            return Verifier(failure: attempts == 1 ? .offline : nil)
        }
        login.signIn()
        identity.isUnlocked = true
        identity.onEvent?(.authenticated)
        try await waitForResult(login)
        #expect(login.state == .failed(.offline))
        login.signIn()
        try await waitForResult(login)
        #expect(identity.started == 1)
        #expect(identity.succeeded == 1)
        login.reset()
        login.signIn()
        #expect(identity.started == 2)
    }

    @Test(.timeLimit(.minutes(1))) func ignoresStaleSuccessAfterWipe() async throws {
        let identity = Identity()
        let (responses, sink) = AsyncStream<CheckedContinuation<Session, Never>>.makeStream()
        let login = AuthorizationCoordinator(mode: .standard, identity: identity, reporting: identity) {
            DeferredVerifier(responses: sink)
        }
        login.signIn()
        identity.onEvent?(.authenticated)
        var iterator = responses.makeAsyncIterator()
        let pending = await iterator.next()
        identity.onEvent?(.wipe)
        pending?.resume(returning: Session(personID: "previous", tenant: "old"))
        try await Task.sleep(for: .milliseconds(20))
        #expect(login.state == .signedOut)
        #expect(identity.succeeded == 0)
    }
}
