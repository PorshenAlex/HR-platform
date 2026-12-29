# FoundationKit

Базовые типы и функции без зависимостей от других пакетов. Подключите продукт `FoundationKitAPI`. Отдельной регистрации или состояния приложения нет.

## Идентификаторы

```swift
import FoundationKitAPI

enum PersonTag {}
enum DepartmentTag {}
typealias PersonID = Tagged<PersonTag, String>
typealias DepartmentID = Tagged<DepartmentTag, String>
let person = PersonID(rawValue: "42")
```

Компилятор различает два типа, даже если строки совпадают. `Codable` сохраняет исходное представление значения. Для обмена с чужим API используйте `rawValue`.

## Повтор операции

```swift
import Foundation
import FoundationKitAPI

func read(_ load: @escaping @Sendable () async throws -> Data) async throws -> Data {
    try await withRetry(policy: .standard, classify: { error in
        (error as? URLError)?.code == .timedOut ? .retry : .stop
    }) { _ in try await load() }
}
```

- Выбирайте безопасные для повтора операции. `.none` выполняет одну попытку. `.standard` даёт до трёх попыток с экспоненциальной задержкой от 0,5 секунды и разбросом ±20 %.
- Счёт начинается с единицы. Классификатор может вернуть `.stop`, `.retry` или явную задержку `.retry(after: .seconds(2))`. При исчерпании попыток пробрасывается последняя ошибка. Отмена прерывает цикл.
- `maxTotalDuration` ограничивает сумму ожиданий между вызовами. Таймаут самой операции настраивается отдельно. Для тестов внедрите `RetrySleeper` и фиксированный `jitterFactor`. Пример с записью задержек есть в тестовом таргете.

## Проверка

Из корня репозитория запустите `make test` или выберите в схеме Pulse набор `FoundationKitTests`.

## FoundationKitTestKit

Подключите отдельный продукт `FoundationKitTestKit` к тестам. Передайте RecordingSleeper в withRetry как sleeper и проверяйте delays. Реального ожидания нет. Отмена выбрасывает CancellationError.

```swift
import FoundationKitAPI
import FoundationKitTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let mock = RecordingSleeper()
    try await mock.sleep(for: .seconds(1))
    #expect(await mock.delays == [.seconds(1)])
}
```
