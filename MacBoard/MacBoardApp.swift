import SwiftUI

@main
struct MacBoardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared

    var body: some Scene {
        WindowGroup("看板", id: "dashboard") {
            DashboardView(model: model)
                .preferredColorScheme(model.settings.appearance.colorScheme)
        }
        .defaultSize(width: 1240, height: 820)
        .windowResizability(.contentMinSize)
        .commands {
            CommandMenu("看板") {
                Button("刷新 API 额度") {
                    model.quota.refreshAll()
                }
                .keyboardShortcut("r", modifiers: .command)

                Button(model.settings.floatingBallEnabled ? "隐藏 API 悬浮球" : "显示 API 悬浮球") {
                    model.settings.floatingBallEnabled.toggle()
                    FloatingBallController.shared.setVisible(
                        model.settings.floatingBallEnabled,
                        model: model
                    )
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView(settings: model.settings, quota: model.quota)
                .preferredColorScheme(model.settings.appearance.colorScheme)
        }
    }
}
