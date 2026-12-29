#if DEBUG
import AuthorizationAPI
import DesignSystemAPI
import DesignSystemImpl
import DevSupportAPI
import DiagnosticsAPI
import RemoteConfigAPI
import StorageUsageAPI
import SwiftUI
import UIKit

public final class DebugWindow: UIWindow {
    static let openMenu = Notification.Name("pulse.debug.openMenu")

    public override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: Self.openMenu, object: self)
        } else {
            super.motionEnded(motion, with: event)
        }
    }
}

public struct DebugMenuPresenter: ViewModifier {
    @Environment(\.pulseTheme) private var theme
    private let authorization: any Authorizing
    private let configuration: any DebugConfiguring
    private let journal: any LoginJournal
    private let config: (any ConfigEditing)?
    private let usage: (any StorageReporting)?
    @State private var presented = false

    public init(
        authorization: any Authorizing, configuration: any DebugConfiguring,
        journal: any LoginJournal, config: (any ConfigEditing)? = nil,
        usage: (any StorageReporting)? = nil
    ) {
        self.config = config
        self.usage = usage
        self.authorization = authorization
        self.configuration = configuration
        self.journal = journal
    }

    public func body(content: Content) -> some View {
        content
            .overlay(alignment: .topTrailing) {
                PulseButtonView(.icon(.debug, label: "Меню отладки") { presented = true })
                    .accessibilityIdentifier("debug.open")
                    .keyboardShortcut("d", modifiers: [.command, .shift])
                    .padding(.trailing, theme.metrics.space.row)
                    .padding(.top, theme.metrics.space.tight)
            }
            .onReceive(NotificationCenter.default.publisher(for: DebugWindow.openMenu)) { _ in
                presented = true
            }
            .sheet(isPresented: $presented) {
                DebugMenu(authorization: authorization, configuration: configuration, journal: journal,
                          config: config, usage: usage)
            }
            .preferredColorScheme(configuration.settings.appearance.colorScheme)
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
    @Environment(\.pulseTheme) private var theme
    private let authorization: any Authorizing
    private let configuration: any DebugConfiguring
    private let journal: any LoginJournal
    private let config: (any ConfigEditing)?
    private let usage: (any StorageReporting)?
    @State private var overrides: ConfigValues
    @State private var draft: DebugSettings
    @State private var logEnabled: Bool
    @State private var confirmation: Confirmation?

    private enum Confirmation: Identifiable {
        case session, defaults
        var id: Self { self }
    }

    init(
        authorization: any Authorizing, configuration: any DebugConfiguring,
        journal: any LoginJournal, config: (any ConfigEditing)? = nil,
        usage: (any StorageReporting)? = nil
    ) {
        self.config = config
        self.usage = usage
        self.authorization = authorization
        self.configuration = configuration
        self.journal = journal
        _overrides = State(initialValue: config?.overrides ?? [:])
        _draft = State(initialValue: configuration.settings)
        _logEnabled = State(initialValue: configuration.logEnabled)
    }

    var body: some View {
        NavigationStack {
            Form {
                session
                if authorization.mode == .demo {
                    simulation
                }
                appSettings
                if let config {
                    Section {
                        NavigationLink {
                            ConfigList(config: config, draft: $overrides)
                        } label: {
                            LabeledContent("Флаги функций", value: overrides.isEmpty ? "Авто" : "Локально · \(overrides.count)")
                        }
                        .accessibilityIdentifier("debug.flags")
                    }
                }
                diagnostics
                if let usage {
                    NavigationLink("Хранилище") { DebugStorage(report: usage) }
                        .accessibilityIdentifier("debug.storage")
                }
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
        .tint(theme.colors[.text(.accent)])
    }

    private var session: some View {
        Section {
            HStack(spacing: theme.metrics.space.row) {
                Image(systemName: theme.icons[authorization.mode == .demo ? .demo : .account])
                    .pulseFont(.title)
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: theme.metrics.space.hair) {
                    Text(sessionTitle).pulseFont(.headline).accessibilityIdentifier("debug.session")
                    Text(Bundle.main.bundleIdentifier ?? "").pulseFont(.code).foregroundStyle(theme.colors[.text(.secondary)])
                }
            }
            if authorization.state != .signedOut {
                Button("Сбросить сессию Пульса", role: .destructive) { confirmation = .session }
                    .accessibilityIdentifier("debug.resetSession")
            }
        }
    }

    private var sessionTitle: String {
        switch authorization.state {
        case .signedOut: "Вход не выполнен"
        case .authenticating: "Выполняется вход"
        case .verifying: "Проверка доступа"
        case .signedIn: authorization.mode == .demo ? "Демосессия" : "Вход выполнен"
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
                DebugJournal(journal: journal)
            } label: {
                Label("Журнал входа", systemImage: theme.icons[.journal])
            }
            .accessibilityIdentifier("debug.journal")
            NavigationLink("Дизайн-система") { DesignCatalog() }
                .accessibilityIdentifier("debug.design")
        }
    }

    private func apply() {
        config?.apply(overrides: overrides)
        configuration.apply(draft, logEnabled: logEnabled)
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
                      overrides = [:]
                  },
                  secondaryButton: .cancel(Text("Отмена")))
        case .session:
            Alert(title: Text("Сбросить сессию Пульса?"),
                  message: Text("Вы вернётесь на экран входа. Несохранённые настройки будут отменены."),
                  primaryButton: .destructive(Text("Сбросить")) {
                      authorization.reset()
                      dismiss()
                  },
                  secondaryButton: .cancel(Text("Отмена")))
        }
    }
}
#endif
