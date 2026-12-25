#if PULSE_SDK_SMOKE && targetEnvironment(simulator)
import XCTest

@MainActor
final class CerberSmoke: XCTestCase {
    func testPresentSDK() {
        let app = XCUIApplication()
        app.launchEnvironment["PULSE_UI_TEST_ID"] = UUID().uuidString
        app.launch()
        XCTAssertTrue(app.buttons["login.cerber"].waitForExistence(timeout: 8))
        app.buttons["login.cerber"].tap()
        // Fresh simulator with no corporate account. Stop before submitting anything.
        XCTAssertTrue(app.buttons["Получить OTP"].waitForExistence(timeout: 12))
        XCTAssertFalse(app.otherElements["session.empty"].exists)
    }
}
#endif
