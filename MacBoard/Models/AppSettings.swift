import Foundation
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case dark
    case light

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .dark: return "深色"
        case .light: return "浅色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

@MainActor
@Observable
final class AppSettings {
    private let defaults = UserDefaults.standard

    private enum Key {
        static let appearance = "appearance"
        static let quotaRefreshMinutes = "quotaRefreshMinutes"
        static let alwaysOnTop = "alwaysOnTop"
        static let floatingBallEnabled = "floatingBallEnabled"
    }

    var appearance: AppAppearance {
        didSet { defaults.set(appearance.rawValue, forKey: Key.appearance) }
    }

    var alwaysOnTop: Bool {
        didSet { defaults.set(alwaysOnTop, forKey: Key.alwaysOnTop) }
    }

    var floatingBallEnabled: Bool {
        didSet { defaults.set(floatingBallEnabled, forKey: Key.floatingBallEnabled) }
    }

    var quotaRefreshMinutes: Int {
        didSet {
            let clamped = min(60, max(1, quotaRefreshMinutes))
            if clamped != quotaRefreshMinutes {
                quotaRefreshMinutes = clamped
                return
            }
            defaults.set(quotaRefreshMinutes, forKey: Key.quotaRefreshMinutes)
        }
    }

    init() {
        let appearanceRaw = defaults.string(forKey: Key.appearance) ?? AppAppearance.dark.rawValue
        appearance = AppAppearance(rawValue: appearanceRaw) ?? .dark

        alwaysOnTop = defaults.object(forKey: Key.alwaysOnTop) as? Bool ?? false
        floatingBallEnabled = defaults.object(forKey: Key.floatingBallEnabled) as? Bool ?? true
        quotaRefreshMinutes = defaults.object(forKey: Key.quotaRefreshMinutes) as? Int ?? 5
    }

    var quotaRefreshInterval: TimeInterval {
        TimeInterval(quotaRefreshMinutes * 60)
    }
}
