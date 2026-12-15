import AppKit
import Foundation

/// 把进程列表按“外层 .app”聚合，供内存与网络明细共用。
enum AppUsageAggregator {
    struct GroupInfo {
        var id: String
        var name: String
        var bundlePath: String?
        var isApp: Bool
        var canQuit: Bool
    }

    private struct MemoryAccumulator {
        var info: GroupInfo
        var pids: [Int32] = []
        var memory: UInt64 = 0
    }

    private struct NetworkAccumulator {
        var info: GroupInfo
        var pids: [Int32] = []
        var downloadRate: Double = 0
        var uploadRate: Double = 0
        var downloadTotal: UInt64 = 0
        var uploadTotal: UInt64 = 0

        var totalRate: Double { downloadRate + uploadRate }
        var totalBytes: UInt64 { downloadTotal + uploadTotal }
    }

    private static var nameCache: [String: String] = [:]

    // MARK: - Memory

    static func memoryGroups(from processes: [ProcessSample], limit: Int = 10) -> [AppMemoryUsage] {
        let regularPaths = regularAppPaths()
        var groups: [String: MemoryAccumulator] = [:]

        for process in processes {
            let info = groupInfo(for: process, regularPaths: regularPaths)
            var group = groups[info.id] ?? MemoryAccumulator(info: info)
            group.pids.append(process.pid)
            group.memory += process.memoryBytes
            groups[info.id] = group
        }

        return groups.values
            .sorted {
                if $0.memory != $1.memory { return $0.memory > $1.memory }
                return $0.info.name.localizedStandardCompare($1.info.name) == .orderedAscending
            }
            .prefix(limit)
            .map { group in
                AppMemoryUsage(
                    id: group.info.id,
                    name: group.info.name,
                    bundlePath: group.info.bundlePath,
                    pids: group.pids,
                    memoryBytes: group.memory,
                    canQuit: group.info.canQuit,
                    isApp: group.info.isApp
                )
            }
    }

    // MARK: - Network

    static func networkGroups(
        from samples: [PIDNetworkSample],
        processes: [ProcessSample],
        limit: Int = 10
    ) -> [AppNetworkUsage] {
        let regularPaths = regularAppPaths()
        let processMap = Dictionary(processes.map { ($0.pid, $0) }, uniquingKeysWith: { first, _ in first })
        var groups: [String: NetworkAccumulator] = [:]

        for sample in samples {
            let process = processMap[sample.pid]
            let info: GroupInfo
            if let process {
                info = groupInfo(for: process, regularPaths: regularPaths)
            } else {
                info = GroupInfo(
                    id: "nettop:\(sample.name)",
                    name: sample.name,
                    bundlePath: nil,
                    isApp: false,
                    canQuit: false
                )
            }

            var group = groups[info.id] ?? NetworkAccumulator(info: info)
            group.pids.append(sample.pid)
            group.downloadRate += sample.downloadBytesPerSecond
            group.uploadRate += sample.uploadBytesPerSecond
            group.downloadTotal += sample.downloadTotal
            group.uploadTotal += sample.uploadTotal
            groups[info.id] = group
        }

        return groups.values
            .filter { $0.totalBytes > 0 || $0.totalRate > 0 }
            .sorted {
                if $0.totalBytes != $1.totalBytes { return $0.totalBytes > $1.totalBytes }
                return $0.totalRate > $1.totalRate
            }
            .prefix(limit)
            .map { group in
                AppNetworkUsage(
                    id: group.info.id,
                    name: group.info.name,
                    bundlePath: group.info.bundlePath,
                    pids: group.pids,
                    downloadBytesPerSecond: group.downloadRate,
                    uploadBytesPerSecond: group.uploadRate,
                    downloadTotal: group.downloadTotal,
                    uploadTotal: group.uploadTotal,
                    isApp: group.info.isApp
                )
            }
    }

    // MARK: - Grouping

    private static func groupInfo(for process: ProcessSample, regularPaths: Set<String>) -> GroupInfo {
        if let appPath = outerAppPath(process.executablePath) {
            return GroupInfo(
                id: appPath,
                name: displayName(forAppAt: appPath),
                bundlePath: appPath,
                isApp: true,
                canQuit: isQuittable(appPath, regularPaths: regularPaths)
            )
        }

        if !process.executablePath.isEmpty {
            let name = URL(fileURLWithPath: process.executablePath).lastPathComponent
            return GroupInfo(
                id: "process:\(name)",
                name: name,
                bundlePath: nil,
                isApp: false,
                canQuit: false
            )
        }

        return GroupInfo(
            id: "process:\(process.name)",
            name: process.name,
            bundlePath: nil,
            isApp: false,
            canQuit: false
        )
    }

    /// 找到可执行文件所属的最外层 .app。
    /// 例如 Chrome Helper 会归到 /Applications/Google Chrome.app。
    static func outerAppPath(_ executablePath: String) -> String? {
        guard !executablePath.isEmpty else { return nil }

        if let range = executablePath.range(of: ".app/") {
            return String(executablePath[..<range.lowerBound]) + ".app"
        }
        if executablePath.hasSuffix(".app") {
            return executablePath
        }
        return nil
    }

    private static func displayName(forAppAt path: String) -> String {
        if let cached = nameCache[path] { return cached }

        let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
        if let app = NSWorkspace.shared.runningApplications.first(where: {
            guard let url = $0.bundleURL else { return false }
            return url.standardizedFileURL.path == standardized
        }), let name = app.localizedName, !name.isEmpty {
            nameCache[path] = name
            return name
        }

        var name = FileManager.default.displayName(atPath: path)
        if name.hasSuffix(".app") {
            name.removeLast(4)
        }
        nameCache[path] = name
        return name
    }

    private static func isQuittable(_ appPath: String, regularPaths: Set<String>) -> Bool {
        guard appPath != Bundle.main.bundlePath else { return false }

        let deniedPrefixes = ["/System/", "/usr/", "/bin/", "/sbin/", "/Library/Apple/"]
        if deniedPrefixes.contains(where: { appPath.hasPrefix($0) }) {
            return false
        }

        if regularPaths.contains(appPath) { return true }
        let resolved = URL(fileURLWithPath: appPath).resolvingSymlinksInPath().path
        return regularPaths.contains(resolved)
    }

    /// 只把有常规窗口的应用视为可退出，避免误杀输入法、后台服务。
    private static func regularAppPaths() -> Set<String> {
        var paths = Set<String>()
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let url = app.bundleURL else { continue }
            paths.insert(url.standardizedFileURL.path)
            paths.insert(url.resolvingSymlinksInPath().path)
        }
        return paths
    }
}
