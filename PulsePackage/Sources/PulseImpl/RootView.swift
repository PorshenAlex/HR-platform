import AuthorizationAPI
import AuthorizationUI
import DesignSystemAPI
import DesignSystemImpl
import SwiftUI
#if DEBUG
import DevSupportImpl
import RemoteConfigAPI
#endif

struct RootView: View {
    @Environment(\.pulseTheme) private var theme
    let platform: Platform

    var body: some View {
        let root = content.onChange(of: platform.authorization.state) { old, _ in
            if case .signedIn = old { platform.router.reset() }
        }
        #if DEBUG
        root.modifier(DebugMenuPresenter(
            authorization: platform.authorization, configuration: platform.debug, journal: platform.journal,
            config: platform.config, usage: platform.usage
        ))
        #else
        root
        #endif
    }

    @ViewBuilder private var content: some View {
        let authorization = platform.authorization
        if case .signedIn = authorization.state {
            @Bindable var router = platform.router
            NavigationStack(path: $router.path) {
                PulseActionPage("Пульс") {
                    Text(authorization.mode == .demo ? "Деморежим" : "Вход выполнен")
                        .pulseFont(.headline)
                        .foregroundStyle(theme.colors[.text(.secondary)])
                        .accessibilityIdentifier("session.mode")
                    #if DEBUG
                    if authorization.mode == .demo, let config = platform.config, config.isEnabled("demo.showMessage") {
                        let lines = Int(min(10, max(1, config.number("demo.lines") ?? 2)))
                        Text(config.string("demo.message") ?? "")
                            .lineLimit(lines)
                            .accessibilityIdentifier("demo.message")
                    }
                    #endif
                    Button("О приложении") { platform.router.push(.about) }
                        .accessibilityIdentifier("session.about")
                    PulseButtonView(.secondary(title: "Выйти", action: {
                        platform.router.reset()
                        authorization.reset()
                    }))
                        .accessibilityIdentifier("session.signOut")
                }
                .navigationDestination(for: AppRoute.self) { route in
                    switch route {
                    case .about:
                        PulseActionPage("О приложении") {
                            Text("Деморежим работает без сети. После выхода сессия завершается.")
                                .pulseFont(.body)
                                .accessibilityIdentifier("about.description")
                            Button("Вернуться") { router.pop() }
                                .accessibilityIdentifier("about.back")
                        }
                    }
                }
            }
        } else {
            LoginView(authorization: authorization)
        }
    }
}
