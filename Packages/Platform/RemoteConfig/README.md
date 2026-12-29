# RemoteConfig

Сервис хранит полный снимок небольшого набора настроек. Список ключей и типы задаёт приложение. Библиотека работает без сети. Экрану достаточно продукта `RemoteConfigAPI` и протокола `ConfigReading`, компоновка использует `RemoteConfigImpl`.

```swift
import Foundation
import RemoteConfigAPI
import RemoteConfigImpl

@MainActor
func example() async throws {
    let config = RemoteConfig(
        defaults: ["enabled": .bool(false), "page": .number(20), "options": .object([:])],
        scope: "demo"
    ) {
        let data = Data(#"{"enabled":true,"options":{"limit":10}}"#.utf8)
        return try JSONDecoder().decode(ConfigValues.self, from: data)
    }
    await config.refresh()
    let limit = try config.decode([String: Int].self, for: "options")?["limit"]
    print(config.isEnabled("enabled"), config.number("page") as Any, limit as Any)
}
```

## Данные и жизненный цикл

- Создавайте экземпляр на `MainActor`. Без `loader` действуют локальные значения. Для сети передайте асинхронную функцию, которая возвращает полный словарь. Сохраняйте исходные имена ключей. Секреты и решения о правах сюда не помещайте.
- `defaults` определяет допустимые типы верхнего уровня. Поддержаны Bool, конечные числа Double, строки, массивы и объекты. Вложенные значения могут содержать null. Неизвестный ключ игнорируется, отсутствующий или неверно типизированный получает значение по умолчанию. Вложенную схему проверяет `decode`.
- `refresh()` объединяет одновременные вызовы. `refresh(force: true)` заменяет активную загрузку. При ошибке возвращается false и сохраняется предыдущий снимок до истечения `maxAge` (по умолчанию сутки). Чтение синхронное. SwiftUI отслеживает `values`, а `updates` сразу отдаёт начальный снимок и хранит только последний изменившийся.
- Для восстановления после запуска передайте `storage` из StorageKit и непустой уникальный `scope`. Для персональных настроек включите в него окружение, организацию и аккаунт. При выходе вызовите `invalidate()`. Он отменяет работу, заменяет сохранённые данные пустым снимком и завершает потоки. Для нового входа создайте новый сервис.
- Только в Debug протокол `ConfigEditing` принимает весь словарь подмен через `apply(overrides:)`. Они переживают обновление и при наличии хранилища перезапуск. Передайте `[:]` для возврата к полученным значениям или исходным настройкам. В Release код подмен исключён.

## Проверка

Из корня репозитория запустите `make test` или выберите в схеме Pulse набор `RemoteConfigTests`.

## RemoteConfigTestKit

Подключите отдельный продукт `RemoteConfigTestKit` к тестам. Передайте начальные значения и необязательный loader. publish меняет снимок вручную, refreshes хранит force. Для проверки TTL и подмен используйте настоящий RemoteConfig.

```swift
import RemoteConfigAPI
import RemoteConfigTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let mock = MockRemoteConfigService { ["a": .bool(true)] }
    var stream = mock.updates.makeAsyncIterator()
    #expect(await stream.next() == [:])
    let refreshed = await mock.refresh(force: true)
    #expect(refreshed && mock.isEnabled("a"))
    #expect(await stream.next() == mock.values)
    mock.invalidate()
    #expect(await stream.next() == nil)
}
```

## Иерархия, типы и изменения ключей

```swift
let schema = try ConfigSchema(
    defaults: ["enabled": .bool(false), "mode": .string("list")],
    parents: ["mode": "enabled"],
    variations: ["mode": ["list", "grid"]]
)
let config = RemoteConfig(schema: schema, scope: "reader")
let mode = ConfigKey<String>("mode")
let current = try config.read(mode)
for await keys in config.changedKeys where keys.contains(mode.name) {
    // Перечитайте mode на MainActor.
}
```

Схема отклоняет циклы, отсутствующих и нелогических родителей, а также недопустимые исходные варианты. Выключенный предок принудительно выключает дочерний Bool и возвращает остальным ключам defaults. Подмены сохраняются до включения. Неизвестный вариант из сети отбрасывается, локальная правка с таким вариантом отклоняется целиком. ConfigKey принимает Decodable, включая строковые enum. Отсутствующий ключ даёт nil, несовместимый тип вызывает ошибку.

Для отдельных изменений внедрите `ConfigChangeReporting`. Каждый подписчик получает набор реально изменившихся итоговых ключей, включая зависимые, без начального события. Поток не объединяет события, поэтому потребляйте его сразу и отменяйте задачу при уходе с экрана. Для медленных подписчиков используйте `updates` с последним снимком.
