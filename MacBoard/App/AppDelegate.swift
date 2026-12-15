import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = AppModel.shared
        if model.settings.floatingBallEnabled {
            FloatingBallController.shared.show(model: model)
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        let model = AppModel.shared
        if model.settings.floatingBallEnabled, !FloatingBallController.shared.isVisible {
            FloatingBallController.shared.show(model: model)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
