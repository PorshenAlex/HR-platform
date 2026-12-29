import AppUpdateAPI
import RemoteConfigAPI

/// Resolves the current policy on demand. RemoteConfig owns refresh and expiry.
@MainActor
public struct ConfigAppUpdateService: AppUpdateService {
    private let config: any ConfigReading
    private let key: String
    private let current: AppVersion?

    public init(config: any ConfigReading, key: String, current: AppVersion? = .current()) {
        self.config = config
        self.key = key
        self.current = current
    }

    private var policy: AppUpdateConfig? {
        try? config.decode(AppUpdateConfig.self, for: key)
    }

    public var requirement: AppUpdateRequirement {
        AppUpdatePolicy.requirement(current: current, config: policy)
    }

    public var availableUpdate: AppUpdatePrompt? {
        AppUpdatePolicy.availableUpdate(current: current, config: policy)
    }
}
