# Files

Пакет загружает и уменьшает изображения для списков и профиля. Владелец сессии предоставляет источник байтов. Экран зависит от `FilesAPI.ImageLoading`, а `FilesImpl` подключается при сборке зависимостей. Внешних зависимостей нет.

```swift
import FilesAPI
import FilesImpl
import UIKit

@MainActor
func preview(bytes: Data) async throws -> UIImage {
    let cache = InMemoryImageCache { _ in bytes }
    let request = ImageRequest(id: "sample-v1", maxPixelSize: 144)
    return try await cache.image(for: request)
}
```

## Подключение к экрану

- В приложении создайте один `InMemoryImageCache` на сессию. Источник может читать ресурс из приложения или запрашивать данные через внедрённый клиент. Проверяйте адрес и ограничения размера при получении данных. Кеш проверяет `inputLimit` (по умолчанию 10 МиБ) после получения байтов и перед декодированием.
- В качестве `id` используйте стабильный идентификатор с версией фото. `maxPixelSize` — большая сторона в пикселях от 1 до 4096. Для 48 точек при масштабе 3 укажите 144. Размер входит в ключ. В SwiftUI передайте `Image(uiImage: image)` в модель аватара.
- `cachedImage(for:)` синхронно возвращает готовое изображение. `image(for:)` объединяет одновременные запросы одного ключа. Загрузка и ImageIO выполняются вне главного актора. Если один клиент отменился, он получит отмену после завершения общей операции. Остальные клиенты получат результат.
- `byteLimit` (по умолчанию 16 МиБ) ограничивает стоимость декодированных изображений в кеше. При нехватке места вытесняются давно не использовавшиеся записи. Слишком крупное изображение возвращается без кеширования. Ошибки не сохраняются. При предупреждении о нехватке памяти кеш очищается.
- При выходе вызовите `clear()` и отпустите экземпляр. Очистка отменяет общие загрузки. Для одиночного локального файла можно вызвать `ImageDownsampling.decodeImage(at:maxPixelSize:)` вне главного актора. Дисковый кеш и отправка файлов в пакет не входят.

## Проверка

Из корня репозитория запустите `make test` или выберите в схеме Pulse набор `FilesTests`.

## FilesTestKit

Подключите отдельный продукт `FilesTestKit` к тестам. Передайте асинхронный обработчик. Он может вернуть картинку, приостановиться или выбросить ошибку. requests учитывает промахи кеша, clear сохраняет историю.

```swift
import UIKit
import FilesAPI
import FilesTestKit
import Testing

@MainActor @Test func testDouble() async throws {
    let mock = MockImageLoader { _ in UIImage() }
    let request = ImageRequest(id: "a", maxPixelSize: 64)
    _ = try await mock.image(for: request)
    #expect(mock.cachedImage(for: request) != nil)
    mock.clear()
    #expect(mock.cachedImage(for: request) == nil)
}
```
