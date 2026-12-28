import AuthorizationAPI
import AuthorizationUI
import DesignSystem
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
    private let platform = AppComposition.makePlatform()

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
        for context in contexts where platform.authorization.handle(context.url) { break }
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
        let authorization = platform.authorization
        if case .signedIn = authorization.state {
            VStack(spacing: 24) {
                PulseWordmark()
                Text(authorization.mode == .demo ? "Деморежим" : "Вход выполнен")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("session.mode")
                Button("Выйти", action: authorization.reset)
                    .buttonStyle(.bordered)
                    .tint(PulsePalette.accent)
                    .accessibilityIdentifier("session.signOut")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            LoginView(authorization: authorization)
        }
    }
}
