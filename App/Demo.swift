#if DEBUG && targetEnvironment(simulator)
import AuthorizationAPI
import AuthorizationImpl
import Diagnostics
import Foundation
import NetworkKit
import StorageKit

// No SDK calls, account data or network traffic. Use the actual Launchpad request and decoder.
@MainActor
enum Demo {
    static func makeCoordinator(
        scenario: DebugSettings.Scenario, preferences: Preferences, file: DiagnosticFile
    ) -> AuthorizationCoordinator {
        AuthorizationCoordinator(
            identity: DemoIdentity(), reporting: LoginDiagnostics(preferences: preferences, file: file)
        ) {
            LaunchpadVerifier(host: "demo.invalid",
                              build: AppBuild(appID: "demo", version: "1", build: "1"),
                              client: DemoClient(scenario: scenario), assertion: { nil })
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

private struct DemoClient: HTTPClient {
    let scenario: DebugSettings.Scenario

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        guard let url = request.url, url.host == "demo.invalid",
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
        else { throw URLError(.badURL) }
        let json: String
        switch scenario {
        case .success:
            json = #"{"success":true,"data":{"user":[{"type":"P.BASIC","tenant":"demo","personUuid":"demo"}]}}"#
        case .denied:
            json = #"{"success":false,"error":{"code":"NO_ACCESS_TO_PILOT"}}"#
        case .offline:
            throw URLError(.notConnectedToInternet)
        case .update:
            json = #"{"success":true,"data":{"versionInfo":{"needUpdate":true,"force":true}}}"#
        }
        return (Data(json.utf8), response)
    }

    func invalidate() {}
}
#endif
