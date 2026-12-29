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
