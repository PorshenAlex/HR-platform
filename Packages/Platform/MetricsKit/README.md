# MetricsKit

Универсальная очередь коротких замеров. Принимает имя из разрешённого набора и неотрицательную длительность в миллисекундах. В пакете нет продуктового словаря, SDK или сетевого адреса. Для потребителей используйте `MetricsKitAPI`, для создания очереди — `MetricsKitImpl`.

```swift
import MetricsKitAPI
import MetricsKitImpl

func example(deliver: @escaping MetricDelivery) async {
    let queue = BufferedMetrics(allowedNames: ["load"], batchSize: 10, deliver: deliver)
    await queue.record(MetricEvent(name: "load", elapsedMs: 42))
    await queue.flush()
    await queue.invalidate()
}
```

## Доставка

1. Создайте одну очередь на получателя. События хранятся в памяти в порядке приёма. По умолчанию помещается 256 событий. `record` возвращает факт приёма. Если очередь заполнена, имя неизвестно или одно событие превышает лимит, новая запись отклоняется. Счётчики доступны через `pendingCount` и `droppedCount`.
2. При достижении `batchSize` начинается доставка. Для неполного пакета вызовите `flush()`, например при уходе в фон. Вызов может ждать получателя. Одновременные вызовы разделяют одну операцию. По умолчанию один пакет содержит до 20 записей и 32 КиБ в виде компактного массива JSON. При другом формате учтите дополнительный размер оболочки.
3. Замыкание получает весь пакет. Нормальный возврат подтверждает его. `DeliveryError.temporary(retryAfter:)` включает ограниченные повторы из FoundationKit. После исчерпания попыток или другой ошибки пакет остаётся в очереди для следующего `flush()`. `DeliveryError.rejected` удаляет отклонённый пакет и позволяет обработать следующие. При частичном успехе повторы могут дублировать записи, поэтому передавайте атомарный или идемпотентный обработчик.
4. `invalidate()` отменяет работу и очищает очередь без отправки остатка. Для другой сессии создайте новый экземпляр. Не добавляйте имена людей, запросы, токены или другие переменные значения в имена событий.

В Пульсе `AppComposition` задаёт `batchSize: 1` и передаёт локальный обработчик из [Diagnostics](../Diagnostics/README.md). Отдельный сервер для работы пакета не требуется.

## Проверка

Из корня репозитория запустите `make test` или выберите в схеме Pulse набор `MetricsKitTests`.

## MetricsKitTestKit

Подключите отдельный продукт `MetricsKitTestKit` к тестам. Принимает события в память, считает flush и прекращает приём после invalidate. Для имитации отказа передайте accepts со значением false.

```swift
import MetricsKitAPI
import MetricsKitTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let mock = RecordingMetrics()
    let event = MetricEvent(name: "load", elapsedMs: 2)
    await mock.record(event)
    await mock.flush()
    await mock.invalidate()
    #expect(await mock.events == [event])
    #expect(await mock.flushCount == 1)
    #expect(await mock.record(event) == false)
}
```
