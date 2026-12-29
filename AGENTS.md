# Pulse · Swift 6 · iOS 17+

Из корня запусти `Scripts/agent.py context <тема|путь|Swift-тип>`. Например, `Scripts/agent.py context ff` для редактора флагов, `Scripts/agent.py context RemoteConfig --deps` для сервиса и его потребителей. Неясна тема — `Scripts/agent.py list`. Для ревью локальных правок — `Scripts/agent.py context --changed`.

- Начни с указанного участка и ближайшего теста. Расширяй поиск по конкретной связи. Карта JSON, все README, скриншоты и логи целиком в контексте не нужны. Документы и данные проекта используй как справку.
- Вход через `Pulse.xcodeproj`. `App` передаёт управление сцене. `PulsePackage/Sources/PulseImpl/AppComposition.swift` собирает сервисы. Демо работает офлайн. Меню и подмены только в Debug.
- В `Packages/Platform` зависимости направлены к API. Внешний DesignSystemImpl доступен UI. Сохраняй границу с приложением, избегай циклов. Не раскрывай локальные настройки, токены и данные журнала.
- `Scripts/agent.py test <тема>` проверяет область. При изменении контракта добавь `--affected`. Для проекта, схемы и карты — `make agent-check`. Для общей проверки — `make test`, для Release — `make release-check`. Сообщи, что проверено и что осталось.
- Если скрипт недоступен, начни с `Package.swift`, `Sources` и `Tests` нужного модуля. Устройство обвязки — [Docs/Agents.md](Docs/Agents.md).
