import AuthorizationAPI
import DesignSystem
import SwiftUI

public struct LoginView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.verticalSizeClass) private var verticalSize
    private let state: LoginState
    private struct Option {
        let title: String
        let id: String
        let action: () -> Void
    }

    private var hint = "Используйте корпоративную\nучётную запись для входа"
    private var primary: Option
    private var secondary: Option?

    public init(state: LoginState, signIn: @escaping () -> Void) {
        self.state = state
        primary = Option(title: state == .signedOut ? "Войти" : "Попробовать снова",
                         id: "login.cerber", action: signIn)
    }

    #if DEBUG && targetEnvironment(simulator)
    public init(state: LoginState, signIn: @escaping () -> Void, demo: @escaping () -> Void,
                demoFirst: Bool) {
        self.init(state: state, signIn: signIn)
        if demoFirst {
            hint = "Демонстрационный режим\nбез подключения к сети"
            primary = Option(title: "Войти в деморежиме", id: "login.demo", action: demo)
            secondary = Option(title: "Войти через Cerber", id: "login.cerber", action: signIn)
        } else {
            secondary = Option(title: "Демо-вход без сети", id: "login.demo", action: demo)
        }
    }
    #endif

    public var body: some View {
        GeometryReader { proxy in
            let compact = verticalSize == .compact || proxy.size.height < 500
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 24)
                    PulseWordmark()
                    if !compact {
                        Spacer(minLength: 24)
                        PulseRibbon()
                            .frame(height: min(320, proxy.size.height * 0.34))
                    }
                    Spacer(minLength: 28)
                    controls
                        .frame(maxWidth: 380)
                        .padding(.horizontal, 24)
                    Spacer(minLength: 24)
                        .frame(maxHeight: 76)
                }
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(PulsePalette.background(scheme).ignoresSafeArea())
        .multilineTextAlignment(.center)
        .tint(scheme == .dark ? .mint : PulsePalette.accent)
    }

    @ViewBuilder private var controls: some View {
        switch state {
        case .authenticating, .verifying:
            ProgressView(state == .verifying ? "Проверяем доступ…" : "Выполняем вход…")
                .controlSize(.large)
                .frame(minHeight: 140)
        case .signedOut, .failed:
            VStack(spacing: 20) {
                if case .failed(let reason) = state {
                    Text(reason.message)
                        .accessibilityIdentifier("login.error")
                } else {
                    Text(hint)
                        .foregroundStyle(Color.primary.opacity(0.68))
                }
                Button(primary.title, action: primary.action)
                    .buttonStyle(PulsePrimaryButton())
                    .accessibilityIdentifier(primary.id)
                if let secondary {
                    Button(secondary.title, action: secondary.action)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier(secondary.id)
                }
            }
        case .signedIn:
            EmptyView()
        }
    }
}

private extension LoginFailure {
    var message: String {
        switch self {
        case .identity: "Не удалось подтвердить вход. Попробуйте ещё раз."
        case .offline: "Проверьте подключение к сети и повторите вход."
        case .accessDenied: "У этой учётной записи нет доступа к Пульсу."
        case .updateRequired: "Для входа обновите Пульс в корпоративном магазине."
        case .configuration: "Не удалось настроить доступ. Обратитесь в поддержку."
        case .invalidResponse, .unavailable: "Не удалось проверить доступ. Попробуйте позже."
        }
    }
}
