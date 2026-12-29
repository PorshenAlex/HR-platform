# NetworkKit

Типизированный HTTP-клиент с внедряемым транспортом. В сервисах достаточно `NetworkKitAPI` и `any APIClient`. Соберите `NetworkKitImpl` в приложении, когда появится адрес API. В автономном демо транспорт не создаётся.

```swift
import Foundation
import NetworkKitAPI
import NetworkKitImpl

struct Entry: Decodable, Sendable { let id: String }

func search(base: URL, text: String) async throws -> [Entry] {
    let http = URLSessionHTTPClient(session: URLSession(configuration: .ephemeral))
    let client = RetryingAPIClient(wrapping: DefaultAPIClient(baseURL: base, httpClient: http))
    return try await client.send(Endpoint<[Entry]>(
        path: "search", query: [URLQueryItem(name: "query", value: text)]
    ))
}
```

## Как собирается запрос

В приложении переиспользуйте клиент в пределах сессии. Передайте доверенный базовый URL без query и fragment. Задавайте относительный путь и отдельные `URLQueryItem`. Кириллица, амперсанд и буквальный плюс кодируются при сборке URL. Для запроса с телом передайте `method` и сериализованные `body`. Тип содержимого по умолчанию JSON.

После `additionalHeaders` по порядку работают `RequestAdapter`. По умолчанию включён только `RequestIDAdapter`. Собственный массив заменяет его. Для авторизации добавьте `BearerTokenAdapter` с асинхронным источником токена. Для другого хоста создайте отдельный клиент. Пакет не записывает запросы и ответы в журнал.

## Ответ и ошибки

- Для 2xx используется новый `JSONDecoder` на каждую попытку. Имена ключей сохраняются. Для другой стратегии передайте `makeDecoder`. Для пустого ответа применяйте `Endpoint<EmptyResponse>` либо задайте `noContentResponse` для 204.
- Сервис может сопоставить ошибку своего контракта через `ErrorPayloadMapper`. Иначе возвращается `NetworkError` с категорией или статусом. Ошибка 401 передаётся владельцу сессии.
- Повторы включаются обёрткой `RetryingAPIClient` только для GET. Повторяются 429, 500, 502, 503, 504 и отдельные сбои транспорта. Числовой `Retry-After` задаёт задержку в секундах с учётом бюджета `RetryPolicy` из FoundationKitAPI. Отменённый поиск прекращает работу.
- В тестах передайте собственный `HTTPClient` и `RetrySleeper`. Пример без обращений к сети есть в `Tests/NetworkKitTests/NetworkTests.swift`.

## Проверка

Из корня репозитория запустите `make test` или выберите в схеме Pulse набор `NetworkKitTests`.

## NetworkKitTestKit

Подключите продукт только к тестам. Передайте `MockHTTPClient([.failure(.timedOut), .response(200, body: Data("true".utf8))])` в DefaultAPIClient. По одному шагу на вызов в порядке поступления. Необязательный delay задаёт отменяемую задержку после выбора шага. Лишний вызов завершится ScriptError.exhausted. После выполнения проверьте `await mock.requests`. Используйте только синтетические заголовки и тела.

Для проверки клиента сервиса без HTTP достаточно `MockAPIClient { request in Data("42".utf8) }`. Обработчик видит параметры до адаптеров и может выбросить ошибку. Тело декодируется обычным JSONDecoder. Пример повторов без ожидания есть в NetworkTests.

## Состояние сети и измерения

Создайте `NetworkReachabilityMonitor()` на MainActor и удерживайте в течение сессии. Для внедрения используйте NetworkReachability. Начальное состояние unknown сменится на offline либо тип подключения с признаками дорогой сети и экономии данных. В `for await path in monitor.updates` отслеживайте переход из offline в online для обновления экрана. Поток выдаёт последнее состояние, пропускает дубликаты и завершается по `stop()`. Повторный запуск требует нового экземпляра. Доступность пути не гарантирует ответа сервера. Результат запроса определяет транспорт.

```swift
let measured = MeasuredHTTPClient(URLSessionHTTPClient(session: .shared)) { metric in
    await collector.append(metric)
}
let client = DefaultAPIClient(baseURL: baseURL, httpClient: measured)
```

Передайте свой быстрый приёмник collector. На каждую попытку он получит метод из HTTPMethod, длительность, размер тела ответа и HTTP-код либо признак ошибки или отмены. Получатель вызывается до возврата результата и не должен выполнять долгую работу. Адрес, заголовки, текст ошибки и тело в измерения не входят. Для ручной диагностики `HeaderRedactor.safeFields` оставляет ограниченный набор технических полей и маскирует произвольные значения. Тестируйте смену пути через `init(events:)` без реальной сети.
