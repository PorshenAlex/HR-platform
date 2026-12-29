import UIKit

/// One session per connected UIKit scene.
@MainActor
public protocol PulseScene: AnyObject {
    func makeWindow(in scene: UIWindowScene) -> UIWindow
    func handle(_ url: URL) -> Bool
    func didEnterBackground()
    func willEnterForeground()
}
