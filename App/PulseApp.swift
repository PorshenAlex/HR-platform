import AuthorizationAPI
import AuthorizationImpl
import AuthorizationUI
import SwiftUI
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private let platform = Platform()

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        #if DEBUG
        let window = DebugWindow(windowScene: scene)
        #else
        let window = UIWindow(windowScene: scene)
        #endif
        window.rootViewController = UIHostingController(rootView: RootView(platform: platform))
        self.window = window
        window.makeKeyAndVisible()
        open(connectionOptions.urlContexts)
    }

    func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
        open(contexts)
    }

    private func open(_ contexts: Set<UIOpenURLContext>) {
        for context in contexts where platform.coordinator.handle(context.url) { break }
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        platform.didEnterBackground()
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        platform.willEnterForeground()
    }
}

private struct RootView: View {
    let platform: Platform

    var body: some View {
        #if DEBUG
        content.modifier(DebugMenuPresenter(platform: platform))
        #else
        content
        #endif
    }

    @ViewBuilder private var content: some View {
        let coordinator = platform.coordinator
        if case .signedIn = coordinator.state {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("session.empty")
        } else {
            #if DEBUG && targetEnvironment(simulator)
            LoginView(state: coordinator.state, signIn: platform.signIn, demo: platform.demoSignIn,
                      demoFirst: coordinator.state == .signedOut ? platform.settings.demoFirst : platform.isDemo)
            #else
            LoginView(state: coordinator.state, signIn: platform.signIn)
            #endif
        }
    }
}
