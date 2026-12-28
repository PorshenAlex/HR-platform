import AuthorizationAPI
import DemoAuthorization
import Diagnostics
import Foundation
import StorageKit

@MainActor
enum AppComposition {
    static func makePlatform() -> Platform {
        let (preferences, file) = storage()
        let reporting = LoginDiagnostics(preferences: preferences, file: file)
        let authorization = DemoAuthorization.make(reporting: reporting) {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-DemoDenied") { return .accessDenied }
            switch preferences.debugSettings.scenario {
            case .success: return nil
            case .denied: return .accessDenied
            case .offline: return .offline
            case .update: return .updateRequired
            }
            #else
            return nil
            #endif
        }
        return Platform(authorization: authorization, preferences: preferences, diagnosticFile: file)
    }

    private static func storage() -> (Preferences, DiagnosticFile) {
        #if DEBUG
        // Keep UI tests isolated from the developer's settings across app launches.
        if let id = ProcessInfo.processInfo.environment["PULSE_UI_TEST_ID"],
           let uuid = UUID(uuidString: id),
           let defaults = UserDefaults(suiteName: "pulse.tests." + uuid.uuidString) {
            let directory = URL.temporaryDirectory.appending(path: uuid.uuidString)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return (Preferences(defaults: defaults), DiagnosticFile(directory: directory))
        }
        #endif
        return (Preferences(), DiagnosticFile())
    }
}
