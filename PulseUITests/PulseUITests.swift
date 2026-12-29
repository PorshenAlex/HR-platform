import XCTest

@MainActor
final class PulseUITests: XCTestCase {
    private func testApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["PULSE_UI_TEST_ID"] = UUID().uuidString
        return app
    }

    private func attachScreenshot(_ app: XCUIApplication, name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func signIn(_ app: XCUIApplication) {
        let button = app.buttons["login.demo"]
        XCTAssertTrue(button.waitForExistence(timeout: 8))
        button.tap()
        let mode = app.staticTexts["session.mode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 5))
        XCTAssertEqual(mode.label, "Деморежим")
        XCTAssertFalse(button.exists)
    }

    func testAboutNavigation() {
        let app = testApp()
        app.launch()
        signIn(app)
        app.buttons["session.about"].tap()
        XCTAssertTrue(app.staticTexts["about.description"].waitForExistence(timeout: 5))
        attachScreenshot(app, name: "About")
        app.buttons["about.back"].tap()
        XCTAssertTrue(app.buttons["session.signOut"].waitForExistence(timeout: 5))
    }

    func testDemoSignInAndSignOut() {
        let app = testApp()
        app.launch()
        XCTAssertTrue(app.buttons["login.demo"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.buttons["login.demo"].label, "Войти в деморежиме")
        attachScreenshot(app, name: "Login")
        signIn(app)
        app.buttons["session.signOut"].tap()
        XCTAssertTrue(app.buttons["login.demo"].waitForExistence(timeout: 5))
        signIn(app)
        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["login.demo"].waitForExistence(timeout: 8))
    }

    #if DEBUG
    private func openMenu(_ app: XCUIApplication) {
        let button = app.buttons["debug.open"]
        XCTAssertTrue(button.waitForExistence(timeout: 8))
        button.tap()
        XCTAssertTrue(app.buttons["debug.apply"].waitForExistence(timeout: 4))
    }

    func testStorageMenu() {
        let app = testApp()
        app.launch()
        openMenu(app)
        let button = app.buttons["debug.storage"]
        if !button.isHittable { app.swipeUp() }
        button.tap()
        let clear = app.buttons["storage.clear.images"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        attachScreenshot(app, name: "Storage")
        clear.tap()
        let confirmation = app.alerts.buttons["Очистить"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 4))
        confirmation.tap()
        XCTAssertTrue(app.buttons["storage.refresh"].waitForExistence(timeout: 4))
        XCTAssertFalse(app.staticTexts["Не удалось очистить кеш"].exists)
    }

    private func selectScenario(_ scenario: String, in app: XCUIApplication) {
        app.buttons["debug.scenario"].tap()
        app.buttons[scenario].tap()
    }

    // On iOS 17 the accessible switch spans the whole Form row.
    private func tapSwitch(_ row: XCUIElement) {
        row.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -32, dy: 0)).tap()
    }

    func testConfigOverrideSurvivesRestartAndCanBeReset() {
        let app = testApp()
        app.launch()
        openMenu(app)
        app.buttons["debug.flags"].tap()
        let flag = app.buttons["flags.demo.showMessage"]
        XCTAssertTrue(flag.waitForExistence(timeout: 4))
        if !flag.isHittable { app.swipeUp() }
        flag.tap()
        let toggle = app.switches["flags.toggle"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 4))
        tapSwitch(toggle)
        app.buttons["flags.save"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["debug.apply"].tap()
        app.terminate()
        app.launch()
        signIn(app)
        XCTAssertTrue(app.staticTexts["demo.message"].waitForExistence(timeout: 4))
        attachScreenshot(app, name: "FlagOverride")
        openMenu(app)
        app.buttons["debug.flags"].tap()
        app.buttons["flags.reset"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["debug.apply"].tap()
        XCTAssertTrue(app.staticTexts["demo.message"].waitForNonExistence(timeout: 4))
    }

    func testDesignCatalogExposesValuesAndAccessState() {
        let app = testApp()
        app.launch()
        openMenu(app)
        let catalog = app.buttons["debug.design"]
        if !catalog.isHittable { app.swipeUp() }
        catalog.tap()
        let index = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Индекс")).firstMatch
        XCTAssertTrue(index.waitForExistence(timeout: 3))
        XCTAssertEqual(index.value as? String, "77,9%")
        attachScreenshot(app, name: "Analytics")
        if !app.buttons["Сотрудники"].exists { app.buttons["Раздел"].tap() }
        app.buttons["Сотрудники"].tap()
        let record = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Сосновская Мария Олеговна")).firstMatch
        XCTAssertTrue(record.waitForExistence(timeout: 3))
        XCTAssertTrue((record.value as? String)?.contains("Нет доступа") == true)
        attachScreenshot(app, name: "People")
        if !app.buttons["Токены"].exists { app.buttons["Раздел"].tap() }
        app.buttons["Токены"].tap()
        XCTAssertTrue(app.staticTexts["Главная"].firstMatch.waitForExistence(timeout: 3))
        attachScreenshot(app, name: "Tokens")
    }

    func testDarkDesignCatalogAndLogin() throws {
        let app = testApp()
        app.launch()
        openMenu(app)
        app.buttons["debug.appearance"].tap()
        app.buttons["Тёмная"].tap()
        let catalog = app.buttons["debug.design"]
        if !catalog.isHittable { app.swipeUp() }
        catalog.tap()
        XCTAssertTrue(app.staticTexts["Вовлечённость"].firstMatch.waitForExistence(timeout: 5))
        attachScreenshot(app, name: "DarkAnalytics")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["debug.apply"].tap()
        XCTAssertTrue(app.buttons["login.demo"].waitForExistence(timeout: 5))
        attachScreenshot(app, name: "DarkLogin")
        try app.performAccessibilityAudit(for: [.hitRegion, .sufficientElementDescription, .textClipped])
    }

    func testLargestTextKeepsLoginAvailable() {
        let app = testApp()
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        let button = app.buttons["login.demo"]
        XCTAssertTrue(button.waitForExistence(timeout: 8))
        if !button.isHittable { app.swipeUp() }
        XCTAssertTrue(button.isHittable)
        attachScreenshot(app, name: "LargeText")
        signIn(app)
    }

    func testDebugMenuAfterDemoAndSessionReset() {
        let app = testApp()
        app.launch()
        signIn(app)
        openMenu(app)
        app.buttons["debug.resetSession"].tap()
        attachScreenshot(app, name: "ResetSession")
        app.alerts.buttons["Сбросить"].tap()
        XCTAssertTrue(app.buttons["login.demo"].waitForExistence(timeout: 5))
    }

    func testDebugMenuPersistsAndCancelsChanges() {
        let app = testApp()
        app.launch()
        openMenu(app)
        attachScreenshot(app, name: "DebugMenu")
        selectScenario("Нужно обновление", in: app)
        app.buttons["debug.apply"].tap()
        app.terminate()
        app.launch()
        openMenu(app)
        selectScenario("Успех", in: app)
        app.buttons["debug.cancel"].tap()
        app.buttons["login.demo"].tap()
        let error = app.staticTexts["login.error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertTrue(error.label.contains("обновите"))
    }

    func testDebugMenuChangesDemoResponseAndAllowsRetry() {
        let app = testApp()
        app.launch()
        openMenu(app)
        selectScenario("Нет сети", in: app)
        app.buttons["debug.apply"].tap()
        app.buttons["login.demo"].tap()
        let error = app.staticTexts["login.error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertTrue(error.label.contains("подключение"))
        attachScreenshot(app, name: "Offline")
        XCTAssertFalse(app.staticTexts["session.mode"].exists)
        openMenu(app)
        selectScenario("Успех", in: app)
        app.buttons["debug.apply"].tap()
        signIn(app)
    }

    func testDebugJournalRecordsDemoLogin() {
        let app = testApp()
        app.launch()
        openMenu(app)
        let record = app.switches["debug.record"].firstMatch
        if !record.isHittable { app.swipeUp() }
        tapSwitch(record)
        XCTAssertEqual(record.value as? String, "1")
        attachScreenshot(app, name: "RecordingEnabled")
        app.buttons["debug.apply"].tap()
        signIn(app)
        openMenu(app)
        let journal = app.buttons["debug.journal"]
        if !journal.isHittable { app.swipeUp() }
        journal.tap()
        XCTAssertTrue(app.staticTexts["Вход выполнен"].firstMatch.waitForExistence(timeout: 4))
    }

    func testDeniedKeepsLoginVisible() {
        let app = testApp()
        app.launchArguments = ["-DemoDenied"]
        app.launch()
        XCTAssertTrue(app.buttons["login.demo"].waitForExistence(timeout: 8))
        app.buttons["login.demo"].tap()
        let error = app.staticTexts["login.error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertTrue(error.label.contains("нет доступа"))
        attachScreenshot(app, name: "Denied")
        XCTAssertTrue(app.buttons["login.demo"].exists)
        XCTAssertFalse(app.staticTexts["session.mode"].exists)
    }
    #endif
}
