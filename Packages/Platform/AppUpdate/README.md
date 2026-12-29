# AppUpdate

Сервис сравнивает установленную версию с правилами из JSON. `AppUpdateAPI` задаёт решение и типы. `AppUpdateImpl` читает объект через `RemoteConfigAPI.ConfigReading`. При необходимости вызывайте чистую функцию `AppUpdatePolicy.requirement(current:config:)` без сервиса.

```swift
import AppUpdateAPI
import AppUpdateImpl
import RemoteConfigAPI

@MainActor
func check(_ config: any ConfigReading) -> AppUpdateRequirement {
    ConfigAppUpdateService(config: config, key: "update").requirement
}
```

Зарегистрируйте ключ `update` в RemoteConfig с исходным значением `.object([:])`. Для проверки в Debug задайте объект вручную. Имя ключа выбирает приложение.

```json
{
  "min_version": "1.2.0",
  "current_version": "1.6.0",
  "force_update_version": ["1.3.1"],
  "soft_update_version": ["1.4", "1.5"],
  "url_for_update": "https://example.org/update"
}
```

## Правила

1. Версия ниже `min_version` или в `force_update_version` даёт `.hard`. Минимальная версия включена в поддерживаемый диапазон.
2. Для `.soft` требуется явное включение в `soft_update_version`. Жёсткое требование приоритетнее. В остальных случаях результат `.none`.
3. `availableUpdate` независимо проверяет, существует ли более новая версия. `1.10` больше `1.9`, а `1.2` равна `1.2.0`. Суффиксы после `-` и `+` отбрасываются. Некорректные версии пропускаются. По умолчанию читается `CFBundleShortVersionString`, для теста задайте `current` явно.
4. Все поля опциональны. Поддерживаются списки строк и строки с разделителем-запятой. Из нескольких актуальных версий берётся наибольшая. Допускаются HTTPS-ссылки с хостом без учётных данных. Перед открытием приложение должно проверить хост по своему списку разрешённых адресов.

Сервис пересчитывает решение при чтении. За срок действия и обновление данных отвечает RemoteConfig. UI решает, где показать предложение и как действовать при недоступной ссылке. Пакет сам не блокирует вход и не выполняет сетевых запросов.

## Проверка

Из корня репозитория запустите `make test` или выберите в схеме Pulse набор `AppUpdateTests`.

## AppUpdateTestKit

Подключите отдельный продукт `AppUpdateTestKit` к тестам. Задайте решение политики и доступное обновление независимо. Меняйте их на MainActor перед проверкой отображения.

```swift
import AppUpdateAPI
import AppUpdateTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let prompt = AppUpdatePrompt(latestVersion: nil, updateURL: nil)
    let mock = MockAppUpdateService(.hard(prompt))
    #expect(mock.availableUpdate == prompt)
    mock.requirement = .none
    #expect(mock.requirement == .none)
}
```

## Повторный показ и наблюдение

```swift
let service = ConfigAppUpdateService(config: config, key: "update",
                                     storage: preferences, repeatAfter: 86_400)
for await decision in service.requirements {
    // Обновите состояние экрана, включая закрытие предложения при .none.
}
// В обработчике кнопки «Позже» передайте именно показанный prompt.
try service.dismiss(prompt)
```

Удерживайте один экземпляр на область настроек. Внедрите `ScopedPreferences` из StorageKit с отдельным namespace для сохранения между запусками. Без хранилища решение запоминается в памяти. Интервал задаётся в секундах, по умолчанию сутки, ноль отключает отсрочку. Ошибка записи передаётся вызывающему коду. Для другой установленной или целевой версии отсрочка не действует. Устаревший prompt игнорируется, hard имеет приоритет, availableUpdate остаётся доступным.

`AppUpdateMonitoring.requirements` на MainActor отдаёт текущее решение, затем последнее изменившееся. Сервис следит за снимками конфигурации и сроком отсрочки. Завершение потока RemoteConfig завершает подписки. Для разового чтения используйте requirement. Привяжите наблюдение к задаче экрана и отменяйте её при уходе.
