# Diagnostics

Локальная диагностика входа. `DiagnosticsAPI` содержит `LoginJournal` и `LoginJournalEntry`. `DiagnosticsImpl` реализует файловый журнал и адаптер `LoginDiagnostics` для `AuthorizationAPI.LoginReporting`. Адаптер использует контракты StorageKit и MetricsKit.

## Подключение

```swift
import DiagnosticsImpl
import MetricsKitImpl
import StorageKitAPI

@MainActor
func makeReporting(preferences: any PreferencesStoring) -> LoginDiagnostics {
    let journal = DiagnosticFile()
    let metrics = BufferedMetrics(
        allowedNames: LoginDiagnostics.eventNames, batchSize: 1,
        deliver: LoginDiagnostics.localDelivery(journal: journal)
    )
    return LoginDiagnostics(preferences: preferences, metrics: metrics)
}
```

Передайте `reporting` провайдеру авторизации и тот же экземпляр журнала меню отладки. Пример находится в [AppComposition](../../../PulsePackage/Sources/PulseImpl/AppComposition.swift). Конкретный буфер создаёт приложение. Diagnostics зависит только от его API.

## Жизненный цикл и данные

- `.started` начинает отсчёт по монотонным часам. При проверке, успехе, ошибке или сбросе адаптер передаёт в OSLog имя события и прошедшие миллисекунды. Список имён фиксирован. Не добавляйте в журнал идентификаторы, токены и тексты серверных ответов.
- По умолчанию файл выключен. В Debug включите **Записывать события входа** и нажмите **Готово** или передайте аргумент запуска `-pulse.flags.diagnosticFile YES`. При выключенной записи новые события не поступают в очередь. Локальный приёмник получает по одной записи и сохраняет её без сети.
- `DiagnosticFile` последовательно пишет в `Caches/pulse-events.jsonl` с полной защитой данных. Лимит по умолчанию 64 КиБ. При переполнении начинается новый журнал. Для тестов передайте существующий временный каталог.
- В Debug откройте **Журнал входа**, чтобы посмотреть свежие события или очистить файл. Скрипт `./Scripts/diagnostics.py UDID` читает журнал симулятора, сверяет список событий и вычисляет медиану успешных входов. Параметр `--export /tmp/events.jsonl` записывает новый файл. В Release просмотр и очистка через меню исключены.

## Проверка

Из корня репозитория запустите `make test` или выберите в схеме Pulse набор `DiagnosticsTests`.
