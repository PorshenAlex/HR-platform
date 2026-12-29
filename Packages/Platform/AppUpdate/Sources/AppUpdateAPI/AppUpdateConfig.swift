import Foundation

public struct AppUpdateConfig: Sendable, Equatable, Decodable {
    public let minVersion: AppVersion?

    public let currentVersion: AppVersion?

    public let forceUpdateVersions: [AppVersion]

    public let softUpdateVersions: [AppVersion]

    public let updateURL: URL?

    public init(
        minVersion: AppVersion? = nil,
        currentVersion: AppVersion? = nil,
        forceUpdateVersions: [AppVersion] = [],
        softUpdateVersions: [AppVersion] = [],
        updateURL: URL? = nil
    ) {
        self.minVersion = minVersion
        self.currentVersion = currentVersion
        self.forceUpdateVersions = forceUpdateVersions
        self.softUpdateVersions = softUpdateVersions
        self.updateURL = updateURL.flatMap(Self.validURL)
    }

    private enum CodingKeys: String, CodingKey {
        case minVersion = "min_version"
        case currentVersion = "current_version"
        case forceUpdateVersion = "force_update_version"
        case softUpdateVersion = "soft_update_version"
        case urlForUpdate = "url_for_update"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        minVersion = Self.version(in: container, forKey: .minVersion)
        currentVersion = Self.versionList(in: container, forKey: .currentVersion).max()
        forceUpdateVersions = Self.versionList(in: container, forKey: .forceUpdateVersion)
        softUpdateVersions = Self.versionList(in: container, forKey: .softUpdateVersion)

        let rawURL = (try? container.decodeIfPresent(String.self, forKey: .urlForUpdate))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        updateURL = rawURL.flatMap(URL.init(string:)).flatMap(Self.validURL)
    }

    private static func validURL(_ url: URL) -> URL? {
        guard url.scheme?.lowercased() == "https", url.host?.isEmpty == false,
              url.user == nil, url.password == nil else { return nil }
        return url
    }

    private static func version(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> AppVersion? {
        guard let raw = try? container.decodeIfPresent(String.self, forKey: key) else { return nil }
        return AppVersion(raw)
    }

    private static func versionList(
        in container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> [AppVersion] {
        if let joined = try? container.decodeIfPresent(String.self, forKey: key) {
            return joined
                .split(separator: ",")
                .compactMap { AppVersion(String($0)) }
        }
        if let list = try? container.decodeIfPresent([String].self, forKey: key) {
            return list.compactMap(AppVersion.init)
        }
        return []
    }
}
