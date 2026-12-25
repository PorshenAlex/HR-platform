#if DEBUG
import AuthorizationAPI
import AuthorizationImpl
import DesignSystem
import StorageKit
import SwiftUI
import UIKit

final class DebugWindow: UIWindow {
    static let openMenu = Notification.Name("pulse.debug.openMenu")

    override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: Self.openMenu, object: self)
        } else {
            super.motionEnded(motion, with: event)
        }
    }
}

struct DebugMenuPresenter: ViewModifier {
    let platform: Platform
    @State private var presented = false

    func body(content: Content) -> some View {
        Group {
            if platform.needsRestart {
                ContentUnavailableView(
                    "Перезапустите Пульс",
                    systemImage: "arrow.clockwise",
                    description: Text("Параметры Cerber изменились. Закройте приложение и откройте его заново или верните прежние настройки в меню отладки.")
                )
            } else {
                content
            }
        }
        .overlay(alignment: .topTrailing) {
            Button { presented = true } label: {
                Image(systemName: "ladybug.fill")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .frame(width: 40, height: 40)
                    .background(.thinMaterial, in: Circle())
                    .overlay(Circle().strokeBorder(.primary.opacity(0.08)))
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Меню отладки")
            .accessibilityIdentifier("debug.open")
            .keyboardShortcut("d", modifiers: [.command, .shift])
            .padding(.trailing, 12)
            .padding(.top, 4)
        }
        .onReceive(NotificationCenter.default.publisher(for: DebugWindow.openMenu)) { _ in
            presented = true
        }
        .sheet(isPresented: $presented) {
            DebugMenu(platform: platform)
        }
        .preferredColorScheme(platform.settings.appearance.colorScheme)
    }
}

private extension DebugSettings.Appearance {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .dark: .dark
        case .light: .light
        }
    }
}

private struct DebugMenu: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let platform: Platform
    @State private var draft: DebugSettings
    @State private var logEnabled: Bool
    @State private var confirmation: Confirmation?

    private enum Confirmation: Identifiable {
        case session, defaults, changeAuth
        var id: Self { self }
    }

    init(platform: Platform) {
        self.platform = platform
        _draft = State(initialValue: platform.settings)
        _logEnabled = State(initialValue: platform.preferences.isEnabled(.diagnosticFile))
    }

    var body: some View {
        NavigationStack {
            Form {
                session
                authorization
                #if targetEnvironment(simulator)
                simulation
                #endif
                appSettings
                diagnostics
                Section {
                    Button("Восстановить настройки", role: .destructive) { confirmation = .defaults }
                        .accessibilityIdentifier("debug.defaults")
                } footer: {
                    Text("Пульс \(platform.build.version) (\(platform.build.build)) · Debug")
                }
            }
            .navigationTitle("Меню отладки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }.accessibilityIdentifier("debug.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        if draft.authorization != platform.settings.authorization,
                           platform.coordinator.state != .signedOut {
                            confirmation = .changeAuth
                        } else {
                            apply()
                        }
                    }
                    .accessibilityIdentifier("debug.apply")
                }
            }
            .alert(item: $confirmation, content: confirm)
        }
        .preferredColorScheme(draft.appearance.colorScheme)
        .tint(scheme == .dark ? .mint : PulsePalette.accent)
    }

    private var session: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: platform.isDemo ? "play.circle.fill" : "person.badge.key.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(sessionTitle).font(.headline).accessibilityIdentifier("debug.session")
                    Text(platform.build.appID).font(.subheadline.monospaced()).foregroundStyle(.secondary)
                }
            }
            if platform.coordinator.state != .signedOut {
                Button("Сбросить сессию Пульса", role: .destructive) { confirmation = .session }
                    .accessibilityIdentifier("debug.resetSession")
            }
        }
    }

    private var sessionTitle: String {
        switch platform.coordinator.state {
        case .signedOut: "Вход не выполнен"
        case .authenticating: "Вход через Cerber"
        case .verifying: "Проверка доступа"
        case .signedIn: platform.isDemo ? "Демосессия" : "Вход через Cerber выполнен"
        case .failed(let reason): "Ошибка входа · \(reason.rawValue)"
        }
    }

    private var authorization: some View {
        let environment = draft.authorization.environment
        return Section {
            Picker("Стенд", selection: $draft.authorization.stand) {
                Text("DEV").tag(DebugSettings.Authorization.Stand.dev)
                Text("ИФТ").tag(DebugSettings.Authorization.Stand.ift)
                Text("ПСИ").tag(DebugSettings.Authorization.Stand.uat)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("debug.stand")
            Toggle("Адрес для VPN", isOn: $draft.authorization.vpn)
                .accessibilityIdentifier("debug.vpn")
            LabeledContent("Сервер", value: environment.host)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Сервер")
                .accessibilityValue(environment.host)
                .accessibilityIdentifier("debug.host")
            LabeledContent("Cerber", value: environment.cerberName)
            Toggle("Беспарольный вход", isOn: $draft.authorization.passwordless)
                .accessibilityIdentifier("debug.passwordless")
        } header: {
            Text("Авторизация")
        } footer: {
            if let started = platform.startedAuthorization, started != draft.authorization {
                Text("Cerber уже запущен. Для применения этих настроек перезапустите Пульс. Текущий сервер — \(started.environment.host).")
            } else {
                Text("VPN подключается отдельно. Беспарольный вход зависит от политики корпоративного устройства.")
            }
        }
    }

    #if targetEnvironment(simulator)
    private var simulation: some View {
        Section("Симулятор") {
            Picker("Основной вход", selection: $draft.demoFirst) {
                Text("Cerber").tag(false)
                Text("Демо").tag(true)
            }
            .accessibilityIdentifier("debug.preferredLogin")
            Picker("Ответ демосервера", selection: $draft.scenario) {
                Text("Успех").tag(DebugSettings.Scenario.success)
                Text("Нет доступа").tag(DebugSettings.Scenario.denied)
                Text("Нет сети").tag(DebugSettings.Scenario.offline)
                Text("Нужно обновление").tag(DebugSettings.Scenario.update)
            }
            .accessibilityIdentifier("debug.scenario")
        }
    }
    #endif

    private var appSettings: some View {
        Section {
            Picker("Тема", selection: $draft.appearance) {
                Text("Системная").tag(DebugSettings.Appearance.system)
                Text("Светлая").tag(DebugSettings.Appearance.light)
                Text("Тёмная").tag(DebugSettings.Appearance.dark)
            }
            .accessibilityIdentifier("debug.appearance")
            Picker("Сброс сессии", selection: $draft.lockDelay) {
                Text("Сразу").tag(DebugSettings.LockDelay.immediately)
                Text("Через 1 мин").tag(DebugSettings.LockDelay.minute)
                Text("Через 5 мин").tag(DebugSettings.LockDelay.fiveMinutes)
                Text("Через 10 мин").tag(DebugSettings.LockDelay.tenMinutes)
            }
            .accessibilityIdentifier("debug.lockDelay")
        } header: {
            Text("Приложение")
        } footer: {
            Text("Интервал отсчитывается с момента сворачивания Пульса.")
        }
    }

    private var diagnostics: some View {
        Section("Диагностика") {
            Toggle("Записывать события входа", isOn: $logEnabled)
                .accessibilityIdentifier("debug.record")
            NavigationLink {
                DebugJournal(file: platform.diagnosticFile)
            } label: {
                Label("Журнал входа", systemImage: "list.bullet.rectangle")
            }
            .accessibilityIdentifier("debug.journal")
        }
    }

    private func apply() {
        platform.apply(draft, logEnabled: logEnabled)
        dismiss()
    }

    private func confirm(_ action: Confirmation) -> Alert {
        switch action {
        case .defaults:
            Alert(title: Text("Восстановить настройки?"),
                  message: Text("Параметры вернутся к исходным значениям. Нажмите «Готово», чтобы сохранить их."),
                  primaryButton: .destructive(Text("Восстановить")) {
                      draft = DebugSettings()
                      logEnabled = false
                  },
                  secondaryButton: .cancel(Text("Отмена")))
        case .session:
            Alert(title: Text("Сбросить сессию Пульса?"),
                  message: Text("Вы вернётесь на экран входа. Учётная запись Cerber сохранится. Несохранённые настройки будут отменены."),
                  primaryButton: .destructive(Text("Сбросить")) {
                      platform.resetSession()
                      dismiss()
                  },
                  secondaryButton: .cancel(Text("Отмена")))
        case .changeAuth:
            Alert(title: Text("Изменить параметры входа?"),
                  message: Text("Текущая сессия Пульса завершится."),
                  primaryButton: .destructive(Text("Применить"), action: apply),
                  secondaryButton: .cancel(Text("Отмена")))
        }
    }
}
#endif
