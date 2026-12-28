import AuthorizationAPI
import DesignSystem
import SwiftUI

public struct LoginView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.verticalSizeClass) private var verticalSize
    private let authorization: any Authorizing

    public init(authorization: any Authorizing) {
        self.authorization = authorization
    }

    private var buttonTitle: String {
        if case .failed = authorization.state { return "Попробовать снова" }
        return authorization.mode == .demo ? "Войти в деморежиме" : "Войти"
    }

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
        switch authorization.state {
        case .authenticating, .verifying:
            ProgressView(authorization.state == .verifying ? "Проверяем доступ…" : "Выполняем вход…")
                .controlSize(.large)
                .frame(minHeight: 140)
        case .signedOut, .failed:
            VStack(spacing: 20) {
                if case .failed(let reason) = authorization.state {
                    Text(reason.message)
                        .accessibilityIdentifier("login.error")
                } else if authorization.mode == .demo {
                    Text("Для входа не нужны сеть\nи учётная запись")
                        .foregroundStyle(Color.primary.opacity(0.68))
                }
                Button(buttonTitle, action: authorization.signIn)
                    .buttonStyle(PulsePrimaryButton())
                    .accessibilityIdentifier(authorization.mode == .demo ? "login.demo" : "login.signIn")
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
        case .updateRequired: "Для входа обновите Пульс."
        case .configuration: "Не удалось настроить доступ. Обратитесь в поддержку."
        case .invalidResponse, .unavailable: "Не удалось проверить доступ. Попробуйте позже."
        }
    }
}
