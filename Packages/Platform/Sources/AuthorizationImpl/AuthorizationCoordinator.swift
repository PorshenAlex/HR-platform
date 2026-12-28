import AuthorizationAPI
import Foundation
import Observation

@MainActor @Observable
public final class AuthorizationCoordinator: Authorizing {
    public let mode: AuthorizationMode
    public private(set) var state: LoginState = .signedOut

    private let identity: any IdentityProvider
    private let makeVerifier: @MainActor () -> any SessionVerifying
    private let reporting: any LoginReporting
    private var verifier: (any SessionVerifying)?
    private var verification: Task<Void, Never>?

    public init(
        mode: AuthorizationMode,
        identity: any IdentityProvider,
        reporting: any LoginReporting,
        makeVerifier: @escaping @MainActor () -> any SessionVerifying
    ) {
        self.mode = mode
        self.identity = identity
        self.reporting = reporting
        self.makeVerifier = makeVerifier
        identity.onEvent = { [weak self] in self?.receive($0) }
    }

    public func signIn() {
        switch state {
        case .failed(let reason) where reason != .identity && identity.isUnlocked:
            // Only reuse an unlocked identity when retrying the backend call.
            reporting.record(.started)
            verify()
        case .signedOut, .failed:
            state = .authenticating
            reporting.record(.started)
            identity.start()
        default:
            break
        }
    }

    public func handle(_ url: URL) -> Bool {
        identity.handle(url)
    }

    public func reset() {
        closeSession()
        state = .signedOut
        reporting.record(.reset)
    }

    private func receive(_ event: IdentityEvent) {
        switch event {
        case .authenticated:
            guard state == .authenticating else { return }
            verify()
        case .failed:
            guard state != .signedOut else { return }
            fail(.identity)
        case .locked:
            // An existing account may need to be unlocked again.
            switch state {
            case .signedIn, .verifying: break
            default: return
            }
            closeSession()
            state = .authenticating
            reporting.record(.started)
        case .wipe:
            // Clearing old data during sign-in must not restart the current attempt.
            if state == .authenticating { closeSession() } else { reset() }
        case .userChanged:
            reset()
        }
    }

    private func verify() {
        state = .verifying
        reporting.record(.verifying)
        let verifier = makeVerifier()
        self.verifier = verifier
        verification = Task { [weak self] in
            do {
                try Task.checkCancellation()
                let session = try await verifier.verify()
                guard !Task.isCancelled, let self else { return }
                self.state = .signedIn(session)
                self.reporting.record(.authorized)
            } catch {
                guard !Task.isCancelled else { return }
                self?.fail(error as? LoginFailure ?? .unavailable)
            }
        }
    }

    private func fail(_ failure: LoginFailure) {
        closeSession()
        state = .failed(failure)
        reporting.record(.failed(failure))
    }

    private func closeSession() {
        verification?.cancel()
        verification = nil
        verifier?.invalidate()
        verifier = nil
    }
}
