import XCTest
import RemoteConfigAPI
import AppUpdateAPI

final class AppUpdateConfigTests: XCTestCase {

    private func decode(_ json: String) throws -> AppUpdateConfig {
        try JSONDecoder().decode(AppUpdateConfig.self, from: Data(json.utf8))
    }

    func testDecodesFullConfigFromDocExample() throws {
        let config = try decode(#"""
        {
          "min_version": "5.4.0",
          "current_version": "5.7.2",
          "force_update_version": "5.7.1, 5.7.2",
          "soft_update_version": "5.6.0",
          "url_for_update": "https://example.com/update"
        }
        """#)

        XCTAssertEqual(config.minVersion, AppVersion("5.4.0"))
        XCTAssertEqual(config.currentVersion, AppVersion("5.7.2"))
        XCTAssertEqual(config.forceUpdateVersions, [AppVersion("5.7.1")!, AppVersion("5.7.2")!])
        XCTAssertEqual(config.softUpdateVersions, [AppVersion("5.6.0")!])
        XCTAssertEqual(config.updateURL?.absoluteString, "https://example.com/update")
    }

    func testDecodesVersionListAsArray() throws {
        let config = try decode(#"{"force_update_version": ["5.7.1", "5.7.2"]}"#)

        XCTAssertEqual(config.forceUpdateVersions, [AppVersion("5.7.1")!, AppVersion("5.7.2")!])
    }

    func testMissingFieldsDecodeAsEmpty() throws {
        let config = try decode("{}")

        XCTAssertNil(config.minVersion)
        XCTAssertNil(config.currentVersion)
        XCTAssertNil(config.updateURL)
        XCTAssertTrue(config.forceUpdateVersions.isEmpty)
        XCTAssertTrue(config.softUpdateVersions.isEmpty)
    }

    func testDropsUnparsableVersions() throws {
        let config = try decode(#"""
        {"min_version": "latest", "force_update_version": "5.7.1, ,бяка, 5.7.2"}
        """#)

        XCTAssertNil(config.minVersion)
        XCTAssertEqual(config.forceUpdateVersions, [AppVersion("5.7.1")!, AppVersion("5.7.2")!])
    }

    func testEmptyURLDecodesAsNil() throws {
        let config = try decode(#"{"url_for_update": "   "}"#)

        XCTAssertNil(config.updateURL)
    }

    func testDecodesFromRemoteConfigJSONTree() throws {
        let tree = RemoteConfigJSON.object([
            "min_version": .string("5.4.0"),
            "current_version": .string("5.7.2"),
            "url_for_update": .string("https://example.com/u")
        ])

        let config = try tree.decode(AppUpdateConfig.self)

        XCTAssertEqual(config.minVersion, AppVersion("5.4.0"))
        XCTAssertEqual(config.currentVersion, AppVersion("5.7.2"))
        XCTAssertEqual(config.updateURL?.absoluteString, "https://example.com/u")
    }

    func testDecodesCurrentVersionAsArray() throws {
        let config = try decode(#"{"current_version": ["1.7.0"]}"#)

        XCTAssertEqual(config.currentVersion, AppVersion("1.7.0"))
    }

    func testCurrentVersionArrayTakesHighest() throws {
        let config = try decode(#"{"current_version": ["1.7.0", "1.10.0", "1.9.0"]}"#)

        XCTAssertEqual(config.currentVersion, AppVersion("1.10.0"))
    }

    func testUnparsableCurrentVersionIsNil() throws {
        XCTAssertNil(try decode(#"{"current_version": "latest"}"#).currentVersion)
        XCTAssertNil(try decode(#"{"current_version": []}"#).currentVersion)
    }
}
