#if DEBUG
import StorageUsageAPI
import SwiftUI

struct DebugStorage: View {
    let report: any StorageReporting
    @State private var items: [StorageItem] = []
    @State private var selection: StorageItem?
    @State private var busy = false
    @State private var failed = false

    var body: some View {
        List {
            if failed { Text("Не удалось очистить кеш").foregroundStyle(.red) }
            ForEach(items) { item in
                Section {
                    LabeledContent(item.title, value: item.bytes.map {
                        ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file)
                    } ?? "Недоступно")
                    if item.canClear {
                        Button("Очистить кеш", role: .destructive) { selection = item }
                            .accessibilityIdentifier("storage.clear." + item.id)
                    }
                }
            }
            Button("Обновить") { Task { await reload() } }
                .accessibilityIdentifier("storage.refresh")
            if busy { ProgressView() }
        }
        .disabled(busy)
        .navigationTitle("Хранилище")
        .task { await reload() }
        .alert(item: $selection) { item in
            Alert(title: Text("Очистить кеш «\(item.title)»?"),
                  message: Text("Данные будут удалены сразу."),
                  primaryButton: .destructive(Text("Очистить")) { Task { await reload(clear: item.id) } },
                  secondaryButton: .cancel(Text("Отмена")))
        }
    }

    private func reload(clear id: String? = nil) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        failed = false
        if let id {
            do { try await report.clear(id: id) } catch { failed = true }
        }
        items = await report.snapshot()
    }
}
#endif
