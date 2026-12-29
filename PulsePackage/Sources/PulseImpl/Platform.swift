import AuthorizationAPI
import NavigationKitImpl
import PulseAPI
import SwiftUI
import UIKit
#if DEBUG
import DevSupportAPI
import DevSupportImpl
import DiagnosticsAPI
import RemoteConfigAPI
import StorageUsageAPI
#endif

enum AppRoute: Hashable, Sendable {
    case about
}

@MainActor
final class Platform: PulseScene {
    let router: Router<AppRoute> = {
        let router = Router<AppRoute>()
        router.register(scheme: "pulse-demo", host: "about") { link in
            guard link.path.isEmpty, link.parameters.isEmpty else { return nil }
            return [.about]
        }
        return router
    }()
    let authorization: any Authorizing
    private var backgrounded: ContinuousClock.Instant?

    #if DEBUG
    let debug: any DebugConfiguring
    let journal: any LoginJournal
    let config: (any ConfigEditing)?
    let usage: (any StorageReporting)?

    init(
        authorization: any Authorizing, debug: any DebugConfiguring,
        journal: any LoginJournal, config: (any ConfigEditing)? = nil,
        usage: (any StorageReporting)? = nil
    ) {
        self.config = config
        self.usage = usage
        self.authorization = authorization
        self.debug = debug
        self.journal = journal
    }
    #else
    init(authorization: any Authorizing) {
        self.authorization = authorization
    }
    #endif

    func makeWindow(in scene: UIWindowScene) -> UIWindow {
        #if DEBUG
        let window = DebugWindow(windowScene: scene)
        #else
        let window = UIWindow(windowScene: scene)
        #endif
        window.rootViewController = UIHostingController(rootView: RootView(platform: self))
        return window
    }

    func handle(_ url: URL) -> Bool {
        if authorization.handle(url) { return true }
        guard case .signedIn = authorization.state else { return false }
        return router.open(url)
    }

    func didEnterBackground() {
        backgrounded = .now
    }

    func willEnterForeground() {
        defer { backgrounded = nil }
        #if DEBUG
        let delay = debug.settings.lockDelay.rawValue
        #else
        let delay = 600
        #endif
        guard let backgrounded, backgrounded.duration(to: .now) >= .seconds(delay) else { return }
        switch authorization.state {
        case .signedIn, .verifying:
            router.reset()
            authorization.reset()
        default: break
        }
    }
}
