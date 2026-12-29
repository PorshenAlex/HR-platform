import Foundation

public struct AppUpdatePrompt: Sendable, Equatable {
    public let latestVersion: AppVersion?

    public let updateURL: URL?

    public init(latestVersion: AppVersion?, updateURL: URL?) {
        self.latestVersion = latestVersion
        self.updateURL = updateURL
    }
}

public enum AppUpdateRequirement: Sendable, Equatable {
    case none

    case soft(AppUpdatePrompt)

    case hard(AppUpdatePrompt)

    public var prompt: AppUpdatePrompt? {
        switch self {
        case .none: return nil
        case .soft(let prompt), .hard(let prompt): return prompt
        }
    }
}

public enum AppUpdatePolicy {
    public static func requirement(
        current: AppVersion?,
        config: AppUpdateConfig?
    ) -> AppUpdateRequirement {
        guard let current, let config else { return .none }

        let prompt = AppUpdatePrompt(
            latestVersion: config.currentVersion,
            updateURL: config.updateURL
        )

        if isForceRequired(current: current, config: config) {
            return .hard(prompt)
        }
        if isSoftRequired(current: current, config: config) {
            return .soft(prompt)
        }
        return .none
    }

    public static func availableUpdate(
        current: AppVersion?,
        config: AppUpdateConfig?
    ) -> AppUpdatePrompt? {
        guard let current, let config, let latest = config.currentVersion, current < latest else {
            return nil
        }
        return AppUpdatePrompt(latestVersion: latest, updateURL: config.updateURL)
    }

    private static func isForceRequired(current: AppVersion, config: AppUpdateConfig) -> Bool {
        if let minVersion = config.minVersion, current < minVersion {
            return true
        }
        return config.forceUpdateVersions.contains(current)
    }

    private static func isSoftRequired(current: AppVersion, config: AppUpdateConfig) -> Bool {
        config.softUpdateVersions.contains(current)
    }
}
