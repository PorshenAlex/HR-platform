import AuthorizationAPI
import AuthorizationImpl
import Foundation

public enum DemoAuthorization {
    /// Read the selected failure once per attempt so a retry can use new debug settings.
    @MainActor
    public static func make(
        reporting: any LoginReporting,
        failure: @escaping @MainActor () -> LoginFailure? = { nil }
    ) -> any Authorizing {
        AuthorizationCoordinator(mode: .demo, identity: DemoIdentity(), reporting: reporting) {
            DemoVerifier(failure: failure())
        }
    }
}

@MainActor
private final class DemoIdentity: IdentityProvider {
    let isUnlocked = false
    var onEvent: ((IdentityEvent) -> Void)?
    func start() { onEvent?(.authenticated) }
    func handle(_ url: URL) -> Bool { false }
}

private struct DemoVerifier: SessionVerifying {
    let failure: LoginFailure?

    func verify() async throws -> Session {
        if let failure { throw failure }
        return Session(personID: "demo", tenant: "demo")
    }

    func invalidate() {}
}
