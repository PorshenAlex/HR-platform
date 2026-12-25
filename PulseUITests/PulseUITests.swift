import XCTest

@MainActor
final class PulseUITests: XCTestCase {
    private func testApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["PULSE_UI_TEST_ID"] = UUID().uuidString
        return app
    }

    #if targetEnvironment(simulator)
    private func openMenu(_ app: XCUIApplication) {
        let button = app.buttons["debug.open"]
        XCTAssertTrue(button.waitForExistence(timeout: 8))
        button.tap()
        XCTAssertTrue(app.buttons["debug.apply"].waitForExistence(timeout: 4))
    }

    // On iOS 17 the accessible switch spans the whole Form row.
    private func tapSwitch(_ row: XCUIElement) {
        row.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -32, dy: 0)).tap()
    }

    func testDebugMenuAfterDemoAndSessionReset() {
        let app = testApp()
        app.launch()
        XCTAssertTrue(app.buttons["login.demo"].waitForExistence(timeout: 8))
        app.buttons["login.demo"].tap()
        XCTAssertTrue(app.otherElements["session.empty"].waitForExistence(timeout: 4))
        openMenu(app)
        app.buttons["debug.resetSession"].tap()
        app.alerts.buttons["Сбросить"].tap()
        XCTAssertTrue(app.buttons["login.cerber"].waitForExistence(timeout: 5))
    }

    func testDebugMenuPersistsAndCancelsChanges() {
        let app = testApp()
        app.launch()
        openMenu(app)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "DebugMenu"
        shot.lifetime = .keepAlways
        add(shot)
        let vpn = app.switches["debug.vpn"].firstMatch
        XCTAssertEqual(vpn.value as? String, "0")
        tapSwitch(vpn)
        XCTAssertEqual(vpn.value as? String, "1")
        let expectedHost = "internet.hr-ift.sberbank.ru"
        let host = app.descendants(matching: .any)["debug.host"].firstMatch
        XCTAssertEqual(host.value as? String, expectedHost)
        app.buttons["debug.apply"].tap()
        app.terminate()
        app.launch()
        openMenu(app)
        XCTAssertEqual(vpn.value as? String, "1")
        XCTAssertEqual(host.value as? String, expectedHost)
        tapSwitch(vpn)
        XCTAssertEqual(vpn.value as? String, "0")
        app.buttons["debug.cancel"].tap()
        openMenu(app)
        XCTAssertEqual(vpn.value as? String, "1")
    }

    func testDebugMenuChangesDemoResponse() {
        let app = testApp()
        app.launch()
        openMenu(app)
        let picker = app.buttons["debug.scenario"]
        if !picker.isHittable { app.swipeUp() }
        picker.tap()
        app.buttons["Нет сети"].tap()
        app.buttons["debug.apply"].tap()
        app.buttons["login.demo"].tap()
        let error = app.staticTexts["login.error"]
        XCTAssertTrue(error.waitForExistence(timeout: 5))
        XCTAssertTrue(error.label.contains("подключение"))
        XCTAssertFalse(app.otherElements["session.empty"].exists)
    }

    func testDebugJournalRecordsDemoLogin() {
        let app = testApp()
        app.launch()
        openMenu(app)
        let record = app.switches["debug.record"].firstMatch
        if !record.isHittable { app.swipeUp() }
        tapSwitch(record)
        XCTAssertEqual(record.value as? String, "1")
        app.buttons["debug.apply"].tap()
        app.buttons["login.demo"].tap()
        XCTAssertTrue(app.otherElements["session.empty"].waitForExistence(timeout: 4))
        openMenu(app)
        let journal = app.buttons["debug.journal"]
        if !journal.isHittable { app.swipeUp() }
        journal.tap()
        XCTAssertTrue(app.staticTexts["Вход выполнен"].firstMatch.waitForExistence(timeout: 4))
    }
    #endif

    func testDemoLoginOpensEmptyScreen() throws {
        #if targetEnvironment(simulator)
        let app = testApp()
        app.launchArguments = ["-pulse.flags.diagnosticFile", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["login.cerber"].waitForExistence(timeout: 8))
        app.buttons["login.demo"].tap()
        XCTAssertTrue(app.otherElements["session.empty"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["login.cerber"].exists)
        XCTAssertEqual(app.staticTexts.count, 0)
        #else
        throw XCTSkip("Demo is only compiled on simulators")
        #endif
    }

    func testPilotDeniedKeepsLoginVisible() throws {
        #if targetEnvironment(simulator)
        let app = testApp()
        app.launchArguments = ["-DemoDenied", "-pulse.flags.diagnosticFile", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["login.demo"].waitForExistence(timeout: 8))
        app.buttons["login.demo"].tap()
        XCTAssertTrue(app.staticTexts["login.error"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["login.cerber"].exists)
        XCTAssertFalse(app.otherElements["session.empty"].exists)
        #else
        throw XCTSkip("Demo is only compiled on simulators")
        #endif
    }
}
