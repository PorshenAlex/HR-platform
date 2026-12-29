#if DEBUG
import RemoteConfigAPI
import SwiftUI

struct ConfigList: View {
    let config: any ConfigEditing
    @Binding var draft: ConfigValues
    @State private var query = ""

    private var keys: [String] {
        config.defaults.keys.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }.sorted()
    }

    var body: some View {
        let raw = config.defaults.merging(config.remote) { _, new in new }.merging(draft) { _, new in new }
        List {
            Section {
                if let date = config.updatedAt {
                    LabeledContent("Обновлено", value: date.formatted())
                }
                Button("Сбросить все подмены", role: .destructive) { draft.removeAll() }
                    .disabled(draft.isEmpty)
                    .accessibilityIdentifier("flags.reset")
            } footer: {
                Text("Изменения вступят в силу после нажатия «Готово» в меню отладки.")
            }
            Section {
                ForEach(keys, id: \.self) { key in
                    if let initial = config.defaults[key] {
                        let remote = config.remote[key]
                        let value = draft[key] ?? remote ?? initial
                        NavigationLink {
                            ConfigEditor(key: key, initial: initial, remote: remote,
                                         choices: config.schema.variations[key]?.sorted(), override: $draft[key])
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(key).font(.body.monospaced()).textSelection(.enabled)
                                Text(value.displayValue.isEmpty ? "Пустая строка" : value.displayValue)
                                    .lineLimit(2).foregroundStyle(.secondary)
                                if let parent = config.schema.blockingParent(of: key, in: raw) {
                                    Text("Не действует, пока выключен \(parent)").font(.caption)
                                }
                                Text(draft[key] != nil ? "Локально" : (remote != nil ? "Получено" : "По умолчанию"))
                                    .font(.caption).foregroundStyle(.tint)
                            }
                        }
                        .accessibilityIdentifier("flags.\(key)")
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Поиск по ключу")
        .autocorrectionDisabled()
        .textInputAutocapitalization(.never)
        .navigationTitle("Флаги функций")
    }
}

enum ConfigInput {
    static func parse(_ text: String, kind: RemoteConfigJSON.Kind) -> RemoteConfigJSON? {
        if kind == .string { return .string(text) }
        if kind == .number {
            let decimal = text.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: ",", with: ".")
            guard let value = Double(decimal), value.isFinite else { return nil }
            return .number(value)
        }
        guard let value = try? JSONDecoder().decode(RemoteConfigJSON.self, from: Data(text.utf8)),
              value.kind == kind else { return nil }
        return value
    }
}

private struct ConfigEditor: View {
    @Environment(\.dismiss) private var dismiss
    let key: String
    let initial: RemoteConfigJSON
    let remote: RemoteConfigJSON?
    let choices: [String]?
    @Binding var override: RemoteConfigJSON?
    @State private var text: String

    init(key: String, initial: RemoteConfigJSON, remote: RemoteConfigJSON?,
         choices: [String]?, override: Binding<RemoteConfigJSON?>) {
        self.key = key
        self.initial = initial
        self.remote = remote
        self.choices = choices
        _override = override
        _text = State(initialValue: (override.wrappedValue ?? remote ?? initial).displayValue)
    }

    private var hint: String {
        switch initial.kind {
        case .bool: "Логическое значение"
        case .number: "Число"
        case .string: "Строка"
        case .object: "Объект JSON"
        case .array: "Массив JSON"
        case .null: "null"
        }
    }

    var body: some View {
        Form {
            Section("Ключ") {
                Text(key).font(.body.monospaced()).textSelection(.enabled)
                LabeledContent("По умолчанию", value: initial.displayValue)
                if let remote { LabeledContent("Получено", value: remote.displayValue) }
            }
            Section {
                if let choices {
                    Picker("Вариант", selection: $text) {
                        ForEach(choices, id: \.self) { Text($0).tag($0) }
                    }
                } else if initial.kind == .bool {
                    Toggle("Включено", isOn: Binding(get: { text == "true" }, set: { text = String($0) }))
                        .accessibilityIdentifier("flags.toggle")
                } else {
                    TextField(hint, text: $text, axis: .vertical)
                        .lineLimit(initial.isContainer ? 4...16 : 1...6)
                        .font(.body.monospaced())
                        .accessibilityLabel(hint)
                        .accessibilityIdentifier("flags.text")
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                if let value = ConfigInput.parse(text, kind: initial.kind) {
                    Button("Использовать значение") {
                        override = value
                        dismiss()
                    }
                    .accessibilityIdentifier("flags.save")
                } else {
                    Text("Проверьте формат. Ожидается \(hint.lowercased()).")
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("flags.invalid")
                }
            } header: {
                Text(hint)
            }
            Button("Сбросить подмену", role: .destructive) {
                override = nil
                dismiss()
            }
            .disabled(override == nil)
        }
        .navigationTitle("Значение флага")
    }
}
#endif
