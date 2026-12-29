#if DEBUG
import DesignSystemAPI
import DesignSystemImpl
import DiagnosticsAPI
import SwiftUI

struct DebugJournal: View {
    @Environment(\.pulseTheme) private var theme
    let journal: any LoginJournal
    @State private var entries: [LoginJournalEntry] = []
    @State private var confirmClear = false
    @State private var failed = false

    var body: some View {
        List {
            if !entries.isEmpty {
                Section {
                    ForEach(entries.indices, id: \.self) { index in
                        let entry = entries[index]
                        LabeledContent(entry.title, value: "\(entry.elapsedMs) мс")
                            .monospacedDigit()
                    }
                } footer: {
                    Text("Время с начала попытки входа. Свежие события сверху.")
                }
            }
        }
        .overlay {
            if entries.isEmpty {
                ContentUnavailableView("Нет событий", systemImage: theme.icons[.journal],
                                       description: Text("Включите запись в меню отладки и выполните вход."))
            }
        }
        .navigationTitle("Журнал входа")
        .toolbar {
            Button("Очистить", role: .destructive) { confirmClear = true }
                .disabled(entries.isEmpty)
        }
        .alert("Очистить журнал входа?", isPresented: $confirmClear) {
            Button("Отмена", role: .cancel) {}
            Button("Удалить", role: .destructive) {
                Task {
                    do {
                        try await journal.clear()
                        entries = []
                    } catch { failed = true }
                }
            }
        }
        .alert("Журнал недоступен", isPresented: $failed) { Button("OK") {} }
        .task {
            do {
                entries = try await journal.read()
            } catch { failed = true }
        }
    }
}

private extension LoginJournalEntry {
    var title: String {
        switch event {
        case "start": "Начало входа"
        case "verification": "Проверка доступа"
        case "success": "Вход выполнен"
        case "reset": "Сессия сброшена"
        default: event
        }
    }
}
#endif
