# StorageKit

Подключите StorageKitAPI в сервисе. В месте сборки импортируйте StorageKitImpl и внедрите экземпляр на нужный срок. Существующий `PreferencesStoring` сохраняет флаги как Bool, остальные значения как JSON Data. Он возвращает nil при ошибке чтения и пропускает ошибки записи ради совместимости. Существующие ключи остаются на месте.

## Настройки с областью действия

```swift
// Выполняется на MainActor
let settings: any ScopedPreferences = ScopedDefaults(namespace: "reader", scope: sessionID)
let limit = StorageKey<Int>("limit.v1")
try settings.write(20, for: limit)
let count = try settings.read(limit) ?? 10
settings.remove(limit)
```

Передавайте непустые стабильные namespace и scope. Используйте непрозрачный локальный идентификатор без личных данных. Компоненты разделены после кодирования. Разные области могут использовать один ключ. Для новой схемы смените версию ключа или перенесите данные явно. Отсутствие даёт nil, несовместимый формат или ошибка кодирования выбрасывают ошибку. Запись идёт в UserDefaults. В тестах передавайте отдельный suite через defaults.

## Секреты

```swift
let vault: any SecretStoring = KeychainStorage(namespace: "reader", scope: sessionID)
try await vault.write(bytes, for: "credential")
let saved = try await vault.read("credential")
try await vault.remove("credential")
```

Актор сериализует обращения к Security. Используются локальные generic password, доступные на разблокированном устройстве с атрибутом WhenUnlockedThisDeviceOnly. Повторная запись обновляет значение. Отсутствие даёт nil, прочие статусы — StorageError.keychain. Не выводите содержимое в журнал. При выходе вызывайте `settings.clear()` и `try await vault.clear()` отдельно. Каждый вызов очищает только свою пару namespace и scope. Повторное удаление безопасно. Тесты подменяют Security на границе вызовов, проверяют состав запроса и обработку статусов. Для проверки реального Keychain нужен подписанный хост с доступом к нему.
