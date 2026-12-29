import XCTest
import AppUpdateAPI

final class AppVersionTests: XCTestCase {


    func testParsesDottedComponents() {
        XCTAssertEqual(AppVersion("1.2.3")?.components, [1, 2, 3])
        XCTAssertEqual(AppVersion("10")?.components, [10])
        XCTAssertEqual(AppVersion("2026.7.21.4")?.components, [2026, 7, 21, 4])
    }

    func testTrimsWhitespaceAndDropsSemverSuffix() {
        XCTAssertEqual(AppVersion("  1.2.3  ")?.components, [1, 2, 3])
        XCTAssertEqual(AppVersion("1.2.3-rc1")?.components, [1, 2, 3])
        XCTAssertEqual(AppVersion("1.2.3+42")?.components, [1, 2, 3])
    }

    func testRejectsNonNumericInput() {
        XCTAssertNil(AppVersion(""))
        XCTAssertNil(AppVersion("   "))
        XCTAssertNil(AppVersion("latest"))
        XCTAssertNil(AppVersion("1.2.x"))
        XCTAssertNil(AppVersion("1..2"))
        XCTAssertNil(AppVersion("-1.2"))
        XCTAssertNil(AppVersion("١.٢"))
    }


    func testComparesNumerically() throws {
        let older = try XCTUnwrap(AppVersion("1.9.0"))
        let newer = try XCTUnwrap(AppVersion("1.10.0"))
        XCTAssertLessThan(older, newer)
    }

    func testMissingComponentsCountAsZero() throws {
        let short = try XCTUnwrap(AppVersion("1.2"))
        let padded = try XCTUnwrap(AppVersion("1.2.0"))
        let higher = try XCTUnwrap(AppVersion("1.2.1"))

        XCTAssertEqual(short, padded)
        XCTAssertEqual(short.hashValue, padded.hashValue)
        XCTAssertLessThan(short, higher)
    }

    func testEqualVersionIsNotLess() throws {
        let version = try XCTUnwrap(AppVersion("3.4.5"))
        XCTAssertFalse(version < version)
    }

    func testDescriptionKeepsNumericPart() {
        XCTAssertEqual(AppVersion("1.2.3-rc1")?.description, "1.2.3")
    }


    func testCurrentReadsShortVersionString() {
        let info: [String: Any] = ["CFBundleShortVersionString": "4.5.6"]
        XCTAssertEqual(AppVersion.current(infoDictionary: info)?.components, [4, 5, 6])
    }

    func testCurrentIsNilWhenVersionMissingOrBroken() {
        XCTAssertNil(AppVersion.current(infoDictionary: nil))
        XCTAssertNil(AppVersion.current(infoDictionary: [:]))
        XCTAssertNil(AppVersion.current(infoDictionary: ["CFBundleShortVersionString": "n/a"]))
    }
}
