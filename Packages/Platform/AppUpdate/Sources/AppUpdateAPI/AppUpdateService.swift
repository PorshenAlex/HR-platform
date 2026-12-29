/// Read on the UI actor. Presentation and navigation belong to the application.
@MainActor
public protocol AppUpdateService {
    var requirement: AppUpdateRequirement { get }
    var availableUpdate: AppUpdatePrompt? { get }
}
