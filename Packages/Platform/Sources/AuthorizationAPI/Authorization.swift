import Foundation
import Observation

public enum AuthorizationMode: Sendable {
    case demo, standard
}

/// The app observes a single implementation for the lifetime of a scene.
@MainActor
public protocol Authorizing: AnyObject, Observable {
    var mode: AuthorizationMode { get }
    var state: LoginState { get }
    func signIn()
    func handle(_ url: URL) -> Bool
    /// End the current session and ignore any outstanding sign-in result.
    func reset()
}

public struct Session: Equatable, Sendable {
    public let personID: String
    public let tenant: String

    public init(personID: String, tenant: String) {
        self.personID = personID
        self.tenant = tenant
    }
}

public enum LoginFailure: String, Error, Sendable {
    case identity, offline, accessDenied, updateRequired, configuration, invalidResponse, unavailable
}

public enum LoginState: Equatable, Sendable {
    case signedOut
    case authenticating
    case verifying
    case signedIn(Session)
    case failed(LoginFailure)
}

public enum IdentityEvent {
    case locked, authenticated, failed, wipe, userChanged
}

@MainActor
public protocol IdentityProvider: AnyObject {
    var onEvent: ((IdentityEvent) -> Void)? { get set }
    var isUnlocked: Bool { get }
    func start()
    func handle(_ url: URL) -> Bool
}

public protocol SessionVerifying: Sendable {
    func verify() async throws -> Session
    func invalidate()
}

public enum LoginEvent: Sendable {
    case started, verifying, authorized, reset
    case failed(LoginFailure)
}

@MainActor
public protocol LoginReporting {
    func record(_ event: LoginEvent)
}
