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
        #if DEBUG
        content.modifier(DebugMenuPresenter(
            authorization: platform.authorization, configuration: platform.debug, journal: platform.journal,
            config: platform.config, usage: platform.usage
        ))
        #else
        content
        #endif
    }

    @ViewBuilder private var content: some View {
        let authorization = platform.authorization
        if case .signedIn = authorization.state {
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
                PulseButtonView(.secondary(title: "Выйти", action: authorization.reset))
                    .accessibilityIdentifier("session.signOut")
            }
        } else {
            LoginView(authorization: authorization)
        }
    }
}
