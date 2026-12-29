import AppUpdateAPI

@MainActor
public final class MockAppUpdateService: AppUpdateService {
    public var requirement: AppUpdateRequirement
    public var availableUpdate: AppUpdatePrompt?

    public init(_ requirement: AppUpdateRequirement = .none, availableUpdate: AppUpdatePrompt? = nil) {
        self.requirement = requirement
        self.availableUpdate = availableUpdate ?? requirement.prompt
    }
}
