import XCTest
import AppUpdateAPI

final class AppUpdatePolicyTests: XCTestCase {

    private func version(_ raw: String) throws -> AppVersion {
        try XCTUnwrap(AppVersion(raw))
    }

    private func requirement(
        current: String?,
        min: String? = nil,
        force: [String] = [],
        soft: [String] = [],
        latest: String? = "5.7.2"
    ) -> AppUpdateRequirement {
        AppUpdatePolicy.requirement(
            current: current.flatMap(AppVersion.init),
            config: AppUpdateConfig(
                minVersion: min.flatMap(AppVersion.init),
                currentVersion: latest.flatMap(AppVersion.init),
                forceUpdateVersions: force.compactMap(AppVersion.init),
                softUpdateVersions: soft.compactMap(AppVersion.init),
                updateURL: URL(string: "https://example.com/update")
            )
        )
    }

    private func kind(_ requirement: AppUpdateRequirement) -> String {
        switch requirement {
        case .none: return "none"
        case .soft: return "soft"
        case .hard: return "hard"
        }
    }


    func testBelowMinVersionIsForce() {
        XCTAssertEqual(kind(requirement(current: "5.3.0", min: "5.4.0")), "hard")
    }

    func testMinimumIsSupported() {
        XCTAssertEqual(kind(requirement(current: "5.4.0", min: "5.4.0")), "none")
    }

    func testEqualityIgnoresTrailingZeros() {
        XCTAssertEqual(kind(requirement(current: "5.4", min: "5.4.0")), "none")
    }

    func testAboveMinVersionIsNone() {
        XCTAssertEqual(kind(requirement(current: "5.5.0", min: "5.4.0")), "none")
    }


    func testVersionListedInForceIsForce() {
        XCTAssertEqual(kind(requirement(current: "5.7.1", force: ["5.7.1", "5.7.2"])), "hard")
    }

    func testVersionListedInSoftIsSoft() {
        XCTAssertEqual(kind(requirement(current: "5.7.2", soft: ["5.7.1", "5.7.2"])), "soft")
    }

    func testVersionOutsideListsIsNone() {
        XCTAssertEqual(kind(requirement(current: "5.8.0", force: ["5.7.1"], soft: ["5.7.2"])), "none")
    }


    func testForceWinsOverSoftWhenBothMatch() {
        let result = requirement(current: "5.7.1", force: ["5.7.1"], soft: ["5.7.1"])
        XCTAssertEqual(kind(result), "hard")
    }

    func testExplicitForceAtMinimum() {
        let result = requirement(current: "5.4.0", min: "5.4.0", force: ["5.4.0"])
        XCTAssertEqual(kind(result), "hard")
    }


    func testNoConfigShowsNothing() {
        let result = AppUpdatePolicy.requirement(current: AppVersion("5.0.0"), config: nil)
        XCTAssertEqual(kind(result), "none")
    }

    func testUnknownCurrentVersionShowsNothing() {
        XCTAssertEqual(kind(requirement(current: nil, min: "99.0.0")), "none")
    }

    func testEmptyConfigShowsNothing() {
        let result = AppUpdatePolicy.requirement(current: AppVersion("5.0.0"), config: AppUpdateConfig())
        XCTAssertEqual(kind(result), "none")
    }


    func testPromptCarriesLatestVersionAndURL() throws {
        let result = requirement(current: "5.3.0", min: "5.4.0", latest: "5.7.2")
        let prompt = try XCTUnwrap(result.prompt)

        XCTAssertEqual(prompt.latestVersion, try version("5.7.2"))
        XCTAssertEqual(prompt.updateURL?.absoluteString, "https://example.com/update")
    }


    private func available(
        current: String?,
        latest: String? = "5.7.2",
        url: String? = "https://example.com/update"
    ) -> AppUpdatePrompt? {
        AppUpdatePolicy.availableUpdate(
            current: current.flatMap(AppVersion.init),
            config: AppUpdateConfig(
                currentVersion: latest.flatMap(AppVersion.init),
                updateURL: url.flatMap(URL.init(string:))
            )
        )
    }

    func testAvailableUpdateWhenInstalledIsBelowLatest() throws {
        XCTAssertEqual(kind(requirement(current: "5.5.0", latest: "5.7.2")), "none")

        let prompt = try XCTUnwrap(available(current: "5.5.0"))
        XCTAssertEqual(prompt.latestVersion, try version("5.7.2"))
        XCTAssertEqual(prompt.updateURL?.absoluteString, "https://example.com/update")
    }

    func testNoAvailableUpdateWhenInstalledEqualsLatest() {
        XCTAssertNil(available(current: "5.7.2"))
        XCTAssertNil(available(current: "5.7", latest: "5.7.0"))
    }

    func testNoAvailableUpdateWhenInstalledIsAboveLatest() {
        XCTAssertNil(available(current: "5.8.0", latest: "5.7.2"))
    }

    func testAvailableUpdateComparesComponentwise() {
        XCTAssertNotNil(available(current: "1.9.0", latest: "1.10.0"))
        XCTAssertNil(available(current: "1.10.0", latest: "1.9.0"))
    }

    func testNoAvailableUpdateWithoutLatestCurrentOrConfig() {
        XCTAssertNil(available(current: "5.0.0", latest: nil))
        XCTAssertNil(available(current: nil))
        XCTAssertNil(AppUpdatePolicy.availableUpdate(current: AppVersion("5.0.0"), config: nil))
    }

    func testAvailableUpdateWithoutURLStillReportsVersion() throws {
        let prompt = try XCTUnwrap(available(current: "5.5.0", url: nil))
        XCTAssertEqual(prompt.latestVersion, try version("5.7.2"))
        XCTAssertNil(prompt.updateURL)
    }
}
