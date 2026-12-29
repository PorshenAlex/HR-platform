/// Read on the UI actor. Presentation and navigation belong to the application.
@MainActor
public protocol AppUpdateService {
    var requirement: AppUpdateRequirement { get }
    var availableUpdate: AppUpdatePrompt? { get }
}

@MainActor
public protocol AppUpdateMonitoring: AppUpdateService {
    var requirements: AsyncStream<AppUpdateRequirement> { get }
    func dismiss(_ prompt: AppUpdatePrompt) throws
}
