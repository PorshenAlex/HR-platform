# Пульс для iPhone и iPad

В этом репозитории приложение работает **только в деморежиме**. Вход доступен без сети, корпоративной учётной записи, стороннего SDK и соседних репозиториев. В Debug и Release используется одна и та же локальная реализация. Планы для главной, поиска сотрудников и профиля собраны в [разборе MVP](Docs/MVP.md).

## Запуск

1. Откройте [Pulse.xcodeproj](Pulse.xcodeproj) в Xcode 16 или новее. Проект использует Swift 6, SwiftUI и UIKit Scenes.
2. Выберите схему `Pulse`, симулятор iPhone или iPad с iOS 17.0 или новее и нажмите ⌘R.
3. Нажмите **Войти в деморежиме**. Появится экран «Деморежим» с кнопкой **Выйти**. При выходе или новом запуске приложение возвращается на экран входа.

Для физического устройства укажите свою команду подписи и при необходимости уникальный bundle ID в `Config/Local.xcconfig` по [примеру](Config/Local.xcconfig.example). Файл исключён из Git.

Экран входа на [iPhone](Docs/Screenshots/iPhone.png) и [iPad](Docs/Screenshots/iPad.png).

## Структура проекта

В [Pulse.xcodeproj](Pulse.xcodeproj/project.pbxproj) приложение явно зависит от локального пакета `PulsePackage`. В навигатор проекта добавлены каталоги пакетов, чтобы [общая схема Pulse](Pulse.xcodeproj/xcshareddata/xcschemes/Pulse.xcscheme) запускала их тесты по ⌘U. При добавлении пакета включите его каталог в группу `Platform` без копирования файлов и добавьте тестовый таргет в **Edit Scheme → Test**.

- В [App](App) находятся делегаты UIKit, иконки и манифест конфиденциальности. Приложение подключает один продукт [PulsePackage](PulsePackage/Package.swift).
- [PulseAPI](PulsePackage/Sources/PulseAPI/PulseScene.swift) задаёт контракт сцены. [PulseImpl](PulsePackage/Sources/PulseImpl) собирает зависимости, создаёт окно и корневой экран, передаёт входящие URL и управляет временем жизни сессии.
- В [Packages/Platform](Packages/Platform) у каждого пакета есть свой `Package.swift`, каталог `Sources` и каталог `Tests`. У сервисов API и реализация разделены по таргетам. Базовые типы и функции FoundationKit доступны из одного API-таргета.

| Пакет | API | Реализация |
| --- | --- | --- |
| [Platform_Authorization](Packages/Platform/Authorization/Package.swift) | `AuthorizationAPI` — сессия, состояния и протоколы входа | `AuthorizationImpl` — координатор. Экран `AuthorizationUI` и провайдер `DemoAuthorization` подключаются отдельно |
| [Platform_DesignSystem](Packages/Platform/DesignSystem/Package.swift) | `DesignSystemAPI` — тема, токены и модели компонентов | `DesignSystemImpl` — компоненты SwiftUI и отрисовка графиков |
| [Platform_StorageUsage](Packages/Platform/StorageUsage/README.md) | `StorageUsageAPI` — источники и размеры кешей | `StorageUsageImpl` — сводка и адресная очистка |
| [Platform_EntityStore](Packages/Platform/EntityStore/README.md) | `EntityStoreAPI` — версии и операции над сущностями | `EntityStoreImpl` — снимки в памяти и подписки |
| [Platform_NavigationKit](Packages/Platform/NavigationKit/README.md) | `NavigationKitAPI` — типизированные маршруты и ссылки | `NavigationKitImpl` — стек и регистрация обработчиков |
| [Platform_StorageKit](Packages/Platform/StorageKit/README.md) | `StorageKitAPI` — флаги, типизированные ключи, секреты | `StorageKitImpl` — UserDefaults и Keychain по областям |
| [Platform_Diagnostics](Packages/Platform/Diagnostics/README.md) | `DiagnosticsAPI` — протокол журнала и формат записи | `DiagnosticsImpl` — OSLog и ограниченный по размеру файл JSONL |
| [Platform_DevSupport](Packages/Platform/DevSupport/README.md) | `DevSupportAPI` — настройки и протокол управления ими | `DevSupportImpl` — меню, просмотр журнала и каталог компонентов в Debug |
| [Platform_RemoteConfig](Packages/Platform/RemoteConfig/README.md) | `RemoteConfigAPI` — снимки настроек и наблюдение за изменениями | `RemoteConfigImpl` — кеш, загрузчик, подмены в Debug |
| [Platform_FoundationKit](Packages/Platform/FoundationKit/README.md) | `FoundationKitAPI` — типизированные идентификаторы и политика повторов | Функция `withRetry` в том же модуле |
| [Platform_NetworkKit](Packages/Platform/NetworkKit/README.md) | `NetworkKitAPI` — описания запросов и контракты клиентов | `NetworkKitImpl` — URLSession, адаптеры и повторы GET |
| [Platform_AppUpdate](Packages/Platform/AppUpdate/README.md) | `AppUpdateAPI` — версии и правила обновления | `AppUpdateImpl` — чтение правил из конфигурации |
| [Platform_Files](Packages/Platform/Files/README.md) | `FilesAPI` — запросы изображений и интерфейс загрузки | `FilesImpl` — миниатюры, кеш в памяти и на диске |
| [Platform_MetricsKit](Packages/Platform/MetricsKit/README.md) | `MetricsKitAPI` — событие, очередь и приёмник | `MetricsKitImpl` — накопление, разбиение на пакеты и повторы |
| [Platform_Observation](Packages/Platform/Observation/README.md) | `ObservationAPI` — правила ротации и интерфейс экспорта | `ObservationImpl` — локальная упаковка JSONL в ZIP |

Пакеты `NetworkKit`, `EntityStore` и `AppUpdate` подключены только для тестирования. В Debug раздел «Хранилище» показывает размер дискового кеша Files и позволяет очистить его. Рабочие экраны пока не требуют сетевого транспорта, проверки версий или загрузки фотографий. Демо использует локальный журнал с MetricsKit и Observation. Для отладки подключён отдельный набор ключей RemoteConfig.

Префикс `Platform_` задаётся в имени пакета. В зависимостях SwiftPM для локального пакета указывайте имя каталога, например `.product(name: "StorageKitAPI", package: "StorageKit")`. Подключайте реализации в [AppComposition](PulsePackage/Sources/PulseImpl/AppComposition.swift), а в сервисах используйте протоколы из API. UI-таргеты могут напрямую использовать компоненты `DesignSystemImpl`.

## Навигация

После входа нажмите **О приложении** или откройте `pulse-demo://about` на симуляторе с активной сессией через `xcrun simctl openurl booted pulse-demo://about`. До входа ссылка не сохраняется. Провайдер авторизации получает URL первым. Маршруты приложения определены в Platform, экраны зарегистрированы в RootView. При выходе стек сбрасывается. [Как добавить маршрут](Packages/Platform/NavigationKit/README.md).

## Тестовые реализации

У NetworkKit, FoundationKit, RemoteConfig, AppUpdate, MetricsKit и Files есть отдельные продукты с суффиксом `TestKit`. Подключайте их к тестовому таргету или отдельному модулю превью. Например, в `dependencies` тестов добавьте `.product(name: "NetworkKitTestKit", package: "NetworkKit")`. Заглушки хранят запросы только в памяти. Создавайте новый экземпляр для каждого теста и используйте вымышленные данные. Карта примеров — `Scripts/agent.py context TestKit`.

## Дизайн-система

[Карта экранов, токенов и компонентов](Docs/DesignSystem.md) описывает источники из Pulse Design, работу с темой и проверку доступности. В Debug откройте меню с жуком и выберите **Дизайн-система**. В каталоге есть [аналитика](Docs/Screenshots/Analytics-iPad.png), [сотрудники](Docs/Screenshots/People-iPhone.png) и токены. Данные каталога не входят в Release.

## Как подключить другую аутентификацию

[AuthorizationAPI](Packages/Platform/Authorization/Sources/AuthorizationAPI/Authorization.swift) доступен как отдельный продукт. Приложение и экран входа используют протокол `Authorizing`. [DemoAuthorization](Packages/Platform/Authorization/Sources/DemoAuthorization/DemoAuthorization.swift) подключается в [AppComposition.makePlatform()](PulsePackage/Sources/PulseImpl/AppComposition.swift).

1. В закрытом репозитории добавьте зависимость от `AuthorizationAPI`. Реализуйте `Authorizing` как `@MainActor @Observable` класс с режимом `.standard`. Методы `signIn()`, `handle(_:)` и `reset()` отвечают за начало входа, обработку входящих URL и завершение сессии.
2. Публикуйте `.signedIn(Session)` только после подтверждения доступа. При ошибке возвращайте `.failed(LoginFailure)`. При сбросе отменяйте текущую попытку и переходите в `.signedOut`. Приложение не переключает провайдера при ошибке.
3. Замените зависимость `DemoAuthorization` в [манифесте PulsePackage](PulsePackage/Package.swift) и вызовы фабрики в `AppComposition` для Debug и Release. Передайте свою реализацию в параметр `authorization` при создании `Platform`. Настройки стендов, SDK, URL-схемы и другие параметры интеграции остаются в закрытой сборке.

Если вход состоит из идентификации и проверки сессии, можно использовать готовый [AuthorizationCoordinator](Packages/Platform/Authorization/Sources/AuthorizationImpl/AuthorizationCoordinator.swift) из продукта `AuthorizationImpl`. Для этого достаточно реализовать `IdentityProvider` и `SessionVerifying`. Координатор принимает провайдера, журнал и фабрику проверки. Он создаёт новую проверку для каждой попытки и игнорирует результат после сброса.

```swift
let authorization = AuthorizationCoordinator(
    mode: .standard,
    identity: identity,
    reporting: reporting,
    makeVerifier: makeVerifier
)
```

Внутри `PulseImpl` режим доступен через `platform.authorization.mode`. Демо возвращает вымышленную сессию с `personID` и `tenant`, равными `"demo"`. Для новых экранов в этом режиме используйте локальные данные.

## Меню отладки

В Debug нажмите значок жука в правом верхнем углу, встряхните устройство или нажмите ⇧⌘D. Меню открывается до и после входа. [Вид на iPhone](Docs/Screenshots/Debug-iPhone.png) и [на iPad](Docs/Screenshots/Debug-iPad.png).

- **Результат входа** задаёт сценарий следующей попытки. Доступны успех, отказ, отсутствие сети и обязательное обновление. Для проверки повтора выберите ошибку, выполните вход, смените сценарий на «Успех» и нажмите «Попробовать снова». Аргумент запуска `-DemoDenied` принудительно выбирает отказ.
- **Приложение** позволяет выбрать тему и интервал сброса сессии после перехода в фон. Без изменений сессия сбрасывается при возврате через 10 минут.
- **Флаги функций** позволяют подменить Bool, строку, число, массив или объект JSON. Для проверки включите `demo.showMessage`, задайте `demo.message` и сохраните изменения. В демосессии появится сообщение. [Подробная инструкция](Packages/Platform/DevSupport/README.md).
- **Диагностика** позволяет включить запись, посмотреть и очистить журнал входа. Кнопка **Сохранить ZIP** в непустом журнале открывает системный диалог сохранения.

**Готово** сохраняет параметры на устройстве. **Отмена** и закрытие жестом отбрасывают изменения. Для возврата к исходным значениям нажмите **Восстановить настройки** и затем **Готово**. В Release меню и выбор сценариев исключены при компиляции.

## Работа с AI-агентами

Короткие правила проекта находятся в [AGENTS.md](AGENTS.md). Из корня выполните `Scripts/agent.py list`, затем `Scripts/agent.py context ff` для примера со сквозным сценарием. [Команды, выбор тестов и обновление карты](Docs/Agents.md).

При изменении функциональности агент [сверяет описания с кодом](Docs/Agents.md#сверка-после-изменений) в той же задаче. `Scripts/agent.py review` показывает темы, которые требуют проверки. Для локальной проверки используйте `make agent-check`, для проверки без Xcode — `make agent-audit`.

Для визуальной проверки выполните `Scripts/agent.py ui --list`, затем `Scripts/agent.py ui testAboutNavigation`. [Выбор нескольких сценариев и повторное использование сборки](Docs/Agents.md#повторный-запуск-ui-сценариев).

## Проверки

```sh
make build
make test
make release-check
```

`make test` запускает тесты Swift Testing и XCTest из всех локальных пакетов и [PulseUITests](PulseUITests) из Xcode-проекта на iPhone 15 Pro и iPad Pro 11″ (M4) с iOS 17.5. Для других симуляторов передайте `PHONE='platform=iOS Simulator,id=…'` и `PAD='platform=iOS Simulator,id=…'`. Тесты проверяют передачу URL, возврат из фона, смену пользователя, отмену проверки, вход, выход, ошибки, повторный вход, дизайн-систему, настройки, флаги, повторы запросов, версионные правила, кеш изображений, очередь метрик и экспорт журнала. Для UI-тестов используются отдельные настройки и временные файлы.

`make release-check` собирает Release для устройств без подписи. Результаты сборки и тестов находятся в `.build/DerivedData`. Каталог переопределяется параметром `DERIVED_DATA`.

## Диагностика

События начала входа, проверки, успеха, сброса и категории ошибок записываются через OSLog в категории `login`. `elapsedMs` измеряет время от начала попытки, включая ожидание пользователя. Для локального файла включите **Записывать события входа** в меню отладки. По умолчанию файл выключен. Аргументы запуска `-pulse.flags.diagnosticFile YES` имеют приоритет над сохранённым значением. Для выгрузки с запущенного симулятора выполните

```sh
xcrun simctl list devices booted
./Scripts/diagnostics.py UDID --export /tmp/pulse-events.jsonl
```

Замените `UDID` идентификатором симулятора. Скрипт выводит счётчики и медиану времени успешных входов, создаёт новый файл, если указан `--export`. Имена событий проверяются по списку. Файл внутри приложения ограничен 64 КиБ, сбрасывается при заполнении и хранится в Caches с полной защитой данных. Сетевой отправки журнала нет.
