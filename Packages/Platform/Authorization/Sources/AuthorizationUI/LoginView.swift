import AuthorizationAPI
import DesignSystemAPI
import DesignSystemImpl
import SwiftUI

public struct LoginView: View {
    @Environment(\.pulseTheme) private var theme
    @AccessibilityFocusState private var errorFocused: Bool
    private let authorization: any Authorizing

    public init(authorization: any Authorizing) {
        self.authorization = authorization
    }

    private var buttonTitle: String {
        if case .failed = authorization.state { return "Попробовать снова" }
        return authorization.mode == .demo ? "Войти в деморежиме" : "Войти"
    }

    public var body: some View {
        PulseActionPage("Пульс") {
            switch authorization.state {
            case .authenticating, .verifying:
                PulseStatusView(.loading(authorization.state == .verifying ? "Проверяем доступ…" : "Выполняем вход…"))
            case .signedOut, .failed:
                if case .failed(let reason) = authorization.state {
                    Text(reason.message)
                        .pulseFont(.body)
                        .foregroundStyle(theme.colors[.text(.negative)])
                        .accessibilityIdentifier("login.error")
                        .accessibilityFocused($errorFocused)
                        .onAppear { errorFocused = true }
                } else if authorization.mode == .demo {
                    Text("Для входа не нужны сеть и учётная запись")
                        .pulseFont(.body)
                        .foregroundStyle(theme.colors[.text(.secondary)])
                }
                PulseButtonView(.primary(title: buttonTitle, action: authorization.signIn))
                    .accessibilityIdentifier(authorization.mode == .demo ? "login.demo" : "login.signIn")
            case .signedIn:
                EmptyView()
            }
        }
    }
}

private extension LoginFailure {
    var message: String {
        switch self {
        case .identity: "Не удалось подтвердить вход. Попробуйте ещё раз."
        case .offline: "Проверьте подключение к сети и повторите вход."
        case .accessDenied: "У этой учётной записи нет доступа к Пульсу."
        case .updateRequired: "Для входа обновите Пульс."
        case .configuration: "Не удалось настроить доступ. Обратитесь в поддержку."
        case .invalidResponse, .unavailable: "Не удалось проверить доступ. Попробуйте позже."
        }
    }
}
