#if DEBUG
import AuthorizationAPI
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
        content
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
        case session, defaults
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
                if platform.authorization.mode == .demo {
                    simulation
                }
                appSettings
                diagnostics
                Section {
                    Button("Восстановить настройки", role: .destructive) { confirmation = .defaults }
                        .accessibilityIdentifier("debug.defaults")
                } footer: {
                    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
                    let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
                    Text("Пульс \(version) (\(build)) · Debug")
                }
            }
            .navigationTitle("Меню отладки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }.accessibilityIdentifier("debug.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово", action: apply)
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
                Image(systemName: platform.authorization.mode == .demo ? "play.circle.fill" : "person.badge.key.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(sessionTitle).font(.headline).accessibilityIdentifier("debug.session")
                    Text(Bundle.main.bundleIdentifier ?? "").font(.subheadline.monospaced()).foregroundStyle(.secondary)
                }
            }
            if platform.authorization.state != .signedOut {
                Button("Сбросить сессию Пульса", role: .destructive) { confirmation = .session }
                    .accessibilityIdentifier("debug.resetSession")
            }
        }
    }

    private var sessionTitle: String {
        switch platform.authorization.state {
        case .signedOut: "Вход не выполнен"
        case .authenticating: "Выполняется вход"
        case .verifying: "Проверка доступа"
        case .signedIn: platform.authorization.mode == .demo ? "Демосессия" : "Вход выполнен"
        case .failed(let reason): "Ошибка входа · \(reason.rawValue)"
        }
    }

    private var simulation: some View {
        Section {
            Picker("Результат входа", selection: $draft.scenario) {
                Text("Успех").tag(DebugSettings.Scenario.success)
                Text("Нет доступа").tag(DebugSettings.Scenario.denied)
                Text("Нет сети").tag(DebugSettings.Scenario.offline)
                Text("Нужно обновление").tag(DebugSettings.Scenario.update)
            }
            .accessibilityIdentifier("debug.scenario")
        } header: {
            Text("Деморежим")
        } footer: {
            Text("Сценарий применяется при следующей попытке входа.")
        }
    }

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
                  message: Text("Вы вернётесь на экран входа. Несохранённые настройки будут отменены."),
                  primaryButton: .destructive(Text("Сбросить")) {
                      platform.authorization.reset()
                      dismiss()
                  },
                  secondaryButton: .cancel(Text("Отмена")))
        }
    }
}
#endif
