import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    let settings = AppSettings()
    let monitor = SystemMonitor()
    let quota = QuotaCenter()

    private init() {
        // 系统监控由看板窗口按需启动；悬浮球只依赖额度刷新。
        quota.startAutoRefresh(interval: settings.quotaRefreshInterval)
    }

    func reloadQuota() {
        quota.startAutoRefresh(interval: settings.quotaRefreshInterval)
    }
}
