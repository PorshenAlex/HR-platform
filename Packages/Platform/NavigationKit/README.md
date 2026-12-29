# NavigationKit

NavigationKitAPI определяет Routing и DeepLink. При сборке сцены создайте один Router из NavigationKitImpl. Владелец экранов объявляет Hashable и Sendable маршруты. Пакет ничего не знает о приложении, правах и конкретных экранах.

```swift
enum Route: Hashable, Sendable { case list, detail(Int) }
let router = Router<Route>()
router.register(scheme: "reader", host: "items") { link in
    guard link.path.count == 1, let id = Int(link.path[0]), id > 0,
          link.parameters.isEmpty else { return nil }
    return [.list, .detail(id)]
}
```

На MainActor передайте `@Bindable var router` в SwiftUI и используйте `NavigationStack(path: $router.path)`. Зарегистрируйте экраны через `navigationDestination(for: Route.self)` с исчерпывающим switch внутри стека. push добавляет экран, pop безопасен на пустом стеке. reset сбрасывает путь на выходе из сессии. Для независимых окон создавайте отдельные экземпляры.

Для внешнего URL сначала проверьте доступ пользователя. Затем вызовите `router.open(url)`. Обработчики вызываются по порядку регистрации для точной пары scheme и host без учёта регистра. Первый непустой результат в смысле Optional заменяет весь путь, [] возвращает к корню, nil передаёт управление дальше. Неизвестный URL оставляет путь без изменений. Регистрация схемы в Info.plist или настройка Universal Links выполняется приложением.

DeepLink декодирует компоненты один раз и отклоняет повторяющиеся параметры, неоднозначные сегменты пути, логин, пароль, порт и фрагмент. Валидируйте значения параметров и набор разрешённых путей в обработчике. Не захватывайте роутер сильной ссылкой в его обработчике. Пример интеграции в приложении находится в PulseImpl/Platform.swift и RootView.swift.
