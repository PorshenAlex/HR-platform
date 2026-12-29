import AuthorizationAPI
import DemoAuthorization
import DiagnosticsAPI
import DiagnosticsImpl
import Foundation
import MetricsKitImpl
import PulseAPI
import StorageKitAPI
import StorageKitImpl
#if DEBUG
import DevSupportAPI
import DevSupportImpl
import ObservationImpl
import RemoteConfigImpl
import FilesImpl
import StorageUsageAPI
import StorageUsageImpl
#endif

@MainActor
public enum AppComposition {
    public static func makePlatform() -> any PulseScene {
        let (preferences, journal) = storage()
        let metrics = BufferedMetrics(
            allowedNames: LoginDiagnostics.eventNames, batchSize: 1,
            deliver: LoginDiagnostics.localDelivery(journal: journal)
        )
        let reporting = LoginDiagnostics(preferences: preferences, metrics: metrics)
        #if DEBUG
        let debug = DebugConfiguration(preferences: preferences)
        let authorization = DemoAuthorization.make(reporting: reporting) {
            if ProcessInfo.processInfo.arguments.contains("-DemoDenied") { return .accessDenied }
            switch debug.settings.scenario {
            case .success: return nil
            case .denied: return .accessDenied
            case .offline: return .offline
            case .update: return .updateRequired
            }
        }
        let config = RemoteConfig(
            defaults: [
                "demo.showMessage": .bool(false),
                "demo.message": .string("Пример сообщения"),
                "demo.lines": .number(2),
                "demo.tags": .array([.string("iOS"), .string("SwiftUI")]),
                "demo.details": .object(["title": .string("Пример")])
            ],
            scope: "demo", storage: preferences
        )
        return Platform(authorization: authorization, debug: debug, journal: journal, config: config,
                        usage: cacheUsage)
        #else
        return Platform(authorization: DemoAuthorization.make(reporting: reporting))
        #endif
    }

    #if DEBUG
    private static let cacheUsage: StorageUsageService = {
        let testID = ProcessInfo.processInfo.environment["PULSE_UI_TEST_ID"].flatMap(UUID.init(uuidString:))
        let disk = ImageDiskCache(scope: testID?.uuidString ?? "demo")
        return StorageUsageService([
            StorageContributor(id: "images", title: "Изображения",
                               measure: { try await disk.usage() }, clear: { try await disk.clear() })
        ])
    }()
    #endif

    private static func storage() -> (any PreferencesStoring, any LoginJournal) {
        #if DEBUG
        // Keep UI tests isolated from the developer's settings across app launches.
        if let id = ProcessInfo.processInfo.environment["PULSE_UI_TEST_ID"],
           let uuid = UUID(uuidString: id),
           let defaults = UserDefaults(suiteName: "pulse.tests." + uuid.uuidString) {
            let directory = URL.temporaryDirectory.appending(path: uuid.uuidString)
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return (Preferences(defaults: defaults), DiagnosticFile(directory: directory, archiver: LogArchiver()))
        }
        return (Preferences(), DiagnosticFile(archiver: LogArchiver()))
        #else
        return (Preferences(), DiagnosticFile())
        #endif
    }
}
