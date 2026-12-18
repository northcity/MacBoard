import AppKit
import SwiftUI

// MARK: - 内存明细

struct MemoryDetailPanel: View {
    var monitor: SystemMonitor
    var onClose: () -> Void

    @State private var quitTarget: AppMemoryUsage?
    @State private var showQuitAlert = false
    @State private var quittingID: String?
    @State private var feedback: String?

    private var apps: [AppMemoryUsage] { monitor.appMemory }
    private var totalUsed: UInt64 { monitor.memory.used }

    private var maxMemory: UInt64 {
        max(1, apps.map(\.memoryBytes).max() ?? 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DetailPanelHeader(
                title: "内存占用明细",
                subtitle: "按应用聚合 · 每 4 秒刷新 · 退出前会再次确认",
                symbol: "memorychip.fill",
                accent: Accent.mint,
                onClose: onClose
            )

            if apps.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在采样各应用内存占用…")
                        .font(.label(10.5))
                        .foregroundStyle(Ink.textTertiary)
                    Spacer()
                }
                .frame(height: 64)
            } else {
                columnHeader

                VStack(spacing: 0) {
                    ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                        MemoryDetailRow(
                            app: app,
                            share: totalUsed > 0 ? Double(app.memoryBytes) / Double(totalUsed) : 0,
                            relative: Double(app.memoryBytes) / Double(maxMemory),
                            isQuitting: quittingID == app.id,
                            onQuit: {
                                quitTarget = app
                                showQuitAlert = true
                            }
                        )

                        if index < apps.count - 1 {
                            Divider()
                                .overlay(Ink.stroke.opacity(0.55))
                        }
                    }
                }
            }

            HStack(spacing: 7) {
                Image(systemName: "info.circle")
                    .font(.system(size: 9))

                Text("内存按各进程物理占用（phys_footprint）求和，共享内存可能重复计算。系统进程与看板自身不可退出。")
                    .lineLimit(2)

                Spacer(minLength: 12)

                if let feedback {
                    Text(feedback)
                        .foregroundStyle(Accent.rose)
                        .lineLimit(1)
                }
            }
            .font(.label(9.5))
            .foregroundStyle(Ink.textTertiary)
        }
        .padding(18)
        .cardSurface()
        .alert("退出应用？", isPresented: $showQuitAlert, presenting: quitTarget) { app in
            Button("退出 \(app.name)", role: .destructive) {
                performQuit(app)
            }
            Button("取消", role: .cancel) {}
        } message: { app in
            Text("\(app.name) 当前占用 \(Format.bytes(app.memoryBytes)) 内存。退出后，未保存的内容可能丢失。")
        }
    }

    private var columnHeader: some View {
        HStack(spacing: 12) {
            Text("应用")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("内存")
                .frame(width: 84, alignment: .trailing)
            Text("占已用")
                .frame(width: 202, alignment: .trailing)
            Text("操作")
                .frame(width: 56, alignment: .trailing)
        }
        .font(.label(9.5))
        .foregroundStyle(Ink.textTertiary)
        .padding(.leading, 38)
        .padding(.trailing, 4)
    }

    private func performQuit(_ app: AppMemoryUsage) {
        guard let bundlePath = app.bundlePath else {
            feedback = "该进程不是可退出的应用。"
            return
        }

        let running = NSWorkspace.shared.runningApplications.filter { running in
            if app.pids.contains(running.processIdentifier) { return true }
            guard let url = running.bundleURL else { return false }
            let path = url.standardizedFileURL.path
            return path == bundlePath || path.hasPrefix(bundlePath + "/")
        }

        let regular = running.filter { $0.activationPolicy == .regular }
        let targets = regular.isEmpty ? running : regular

        guard !targets.isEmpty else {
            feedback = "没有找到正在运行的应用进程。"
            return
        }

        feedback = nil
        quittingID = app.id

        let sent = targets.map { $0.terminate() }.contains(true)
        if !sent {
            quittingID = nil
            feedback = "未能发送退出请求，请手动退出。"
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            if quittingID == app.id {
                quittingID = nil
            }
        }
    }
}

private struct MemoryDetailRow: View {
    var app: AppMemoryUsage
    var share: Double
    var relative: Double
    var isQuitting: Bool
    var onQuit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            AppIconView(path: app.bundlePath, size: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.label(11.5, weight: .semibold))
                    .foregroundStyle(Ink.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(app.isApp ? "\(app.processCount) 个进程" : "系统进程")

                    if app.isApp && !app.canQuit {
                        Text("受保护")
                            .foregroundStyle(Accent.amber.opacity(0.9))
                    }
                }
                .font(.label(9.5))
                .foregroundStyle(Ink.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(Format.bytes(app.memoryBytes))
                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(Ink.textPrimary)
                .frame(width: 84, alignment: .trailing)

            HStack(spacing: 8) {
                UsageBar(value: min(1, relative), color: Accent.mint, height: 4)
                    .frame(width: 150)

                Text(Format.percent(share))
                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                    .foregroundStyle(Ink.textTertiary)
                    .frame(width: 44, alignment: .trailing)
            }
            .frame(width: 202, alignment: .trailing)

            Group {
                if app.canQuit {
                    Button(action: onQuit) {
                        Text(isQuitting ? "退出中" : "退出")
                            .font(.label(9.5, weight: .semibold))
                            .foregroundStyle(Accent.rose)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Accent.rose.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(isQuitting)
                    .help("退出 \(app.name)")
                    .accessibilityLabel("退出 \(app.name)")
                } else {
                    Text("—")
                        .font(.label(10))
                        .foregroundStyle(Ink.textTertiary)
                }
            }
            .frame(width: 56, alignment: .trailing)
        }
        .frame(height: 44)
        .padding(.horizontal, 4)
    }
}

// MARK: - 网络明细

struct NetworkDetailPanel: View {
    var monitor: SystemMonitor
    var onClose: () -> Void

    private var apps: [AppNetworkUsage] { monitor.appNetwork }
    private var error: String? { monitor.appNetworkError }
    private var sampledAt: Date? { monitor.appNetworkSampledAt }

    private var maxTotal: UInt64 {
        max(1, apps.map(\.totalBytes).max() ?? 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DetailPanelHeader(
                title: "各应用网络流量",
                subtitle: "TCP + UDP · 每 4 秒采样 · 累计自进程启动",
                symbol: "network",
                accent: Accent.blue,
                onClose: onClose
            )

            if apps.isEmpty {
                HStack(spacing: 10) {
                    if let error {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Accent.amber)
                        Text(error)
                            .font(.label(10.5))
                            .foregroundStyle(Ink.textTertiary)
                    } else {
                        ProgressView()
                            .controlSize(.small)
                        Text("正在采样各应用流量，约 3 秒后显示…")
                            .font(.label(10.5))
                            .foregroundStyle(Ink.textTertiary)
                    }
                    Spacer()
                }
                .frame(height: 64)
            } else {
                columnHeader

                VStack(spacing: 0) {
                    ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                        NetworkDetailRow(
                            app: app,
                            relative: Double(app.totalBytes) / Double(maxTotal)
                        )

                        if index < apps.count - 1 {
                            Divider()
                                .overlay(Ink.stroke.opacity(0.55))
                        }
                    }
                }
            }

            HStack(spacing: 7) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 9))

                Text("流量来自本机 nettop，仅统计 TCP/UDP；累计值为各进程启动以来的总量。")
                    .lineLimit(2)

                Spacer(minLength: 12)

                if let sampledAt {
                    Text("更新于 \(Format.clock(sampledAt))")
                        .monospacedDigit()
                }
            }
            .font(.label(9.5))
            .foregroundStyle(Ink.textTertiary)
        }
        .padding(18)
        .cardSurface()
    }

    private var columnHeader: some View {
        HStack(spacing: 12) {
            Text("应用")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("下行")
                .frame(width: 92, alignment: .trailing)
            Text("上行")
                .frame(width: 92, alignment: .trailing)
            Text("累计流量")
                .frame(width: 190, alignment: .trailing)
            Text("相对流量")
                .frame(width: 120, alignment: .trailing)
        }
        .font(.label(9.5))
        .foregroundStyle(Ink.textTertiary)
        .padding(.leading, 38)
        .padding(.trailing, 4)
    }
}

private struct NetworkDetailRow: View {
    var app: AppNetworkUsage
    var relative: Double

    var body: some View {
        HStack(spacing: 12) {
            AppIconView(path: app.bundlePath, size: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.label(11.5, weight: .semibold))
                    .foregroundStyle(Ink.textPrimary)
                    .lineLimit(1)

                Text(app.isApp ? "\(app.processCount) 个进程" : "系统进程")
                    .font(.label(9.5))
                    .foregroundStyle(Ink.textTertiary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            SpeedCell(
                symbol: "arrow.down",
                value: app.downloadBytesPerSecond,
                color: Accent.blue
            )
            .frame(width: 92, alignment: .trailing)

            SpeedCell(
                symbol: "arrow.up",
                value: app.uploadBytesPerSecond,
                color: Accent.cyan
            )
            .frame(width: 92, alignment: .trailing)

            HStack(spacing: 8) {
                Text("↓ \(Format.bytes(app.downloadTotal))")
                    .foregroundStyle(Ink.textSecondary)
                Text("↑ \(Format.bytes(app.uploadTotal))")
                    .foregroundStyle(Ink.textTertiary)
            }
            .font(.system(size: 9.5).monospacedDigit())
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(width: 190, alignment: .trailing)

            UsageBar(value: min(1, relative), color: Accent.blue, height: 4)
                .frame(width: 120)
        }
        .frame(height: 44)
        .padding(.horizontal, 4)
    }
}

private struct SpeedCell: View {
    var symbol: String
    var value: Double
    var color: Color

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 7.5, weight: .bold))
                .foregroundStyle(color)

            Text(Format.speed(value))
                .font(.system(size: 10, weight: .medium).monospacedDigit())
                .foregroundStyle(Ink.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}

// MARK: - 共用组件

private struct DetailPanelHeader: View {
    var title: String
    var subtitle: String
    var symbol: String
    var accent: Color
    var onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(accent.opacity(0.14))
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(accent)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Ink.textPrimary)
                Text(subtitle)
                    .font(.label(10))
                    .foregroundStyle(Ink.textTertiary)
            }

            Spacer()

            Button(action: onClose) {
                HStack(spacing: 4) {
                    Text("收起")
                    Image(systemName: "chevron.up")
                        .font(.system(size: 7.5, weight: .bold))
                }
                .font(.label(10, weight: .semibold))
                .foregroundStyle(Ink.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(Ink.surfaceRaised)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Ink.stroke, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
    }
}

struct AppIconView: View {
    var path: String?
    var size: CGFloat = 26

    var body: some View {
        Group {
            if let image = AppIconCache.shared.icon(for: path) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
            } else {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(Ink.surfaceRaised)
                    .overlay(
                        Image(systemName: "gearshape.2.fill")
                            .font(.system(size: size * 0.4, weight: .semibold))
                            .foregroundStyle(Ink.textTertiary)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .strokeBorder(Ink.stroke, lineWidth: 1)
                    )
            }
        }
        .frame(width: size, height: size)
    }
}

@MainActor
private final class AppIconCache {
    static let shared = AppIconCache()

    private let cache = NSCache<NSString, NSImage>()
    private var missing = Set<String>()

    func icon(for path: String?) -> NSImage? {
        guard let path, !path.isEmpty else { return nil }

        let key = path as NSString
        if let image = cache.object(forKey: key) {
            return image
        }
        guard !missing.contains(path) else { return nil }
        guard FileManager.default.fileExists(atPath: path) else {
            missing.insert(path)
            return nil
        }

        let image = NSWorkspace.shared.icon(forFile: path)
        cache.setObject(image, forKey: key)
        return image
    }
}
