import SwiftUI

struct CPUCard: View {
    var snapshot: SystemSnapshot
    var history: MetricHistory

    private var cpu: CPUSample { snapshot.cpu }

    var body: some View {
        DashboardCard(
            title: "处理器",
            subtitle: "\(cpu.logicalCores) 线程 · \(cpu.performanceCores)P + \(cpu.efficiencyCores)E",
            symbol: "cpu",
            accent: Accent.cyan,
            trailing: {
                StatusPill(
                    text: cpu.totalUsage > 0.8 ? "高负载" : "运行正常",
                    color: cpu.totalUsage > 0.8 ? Accent.rose : Accent.mint
                )
            }
        ) {
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text(Format.percent(cpu.totalUsage))
                    .font(.metric(46))
                    .foregroundStyle(Ink.textPrimary)
                Text("总占用")
                    .font(.label(11))
                    .foregroundStyle(Ink.textTertiary)
                    .padding(.leading, 6)

                Spacer()

                Text("用户 \(Format.percent(cpu.userUsage)) · 系统 \(Format.percent(cpu.systemUsage))")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(Ink.textTertiary)
            }

            Sparkline(values: history.cpu, color: Accent.cyan, fixedMax: 1)
                .frame(height: 42)

            CoreGrid(cores: cpu.perCore, performanceCores: cpu.performanceCores)
                .frame(height: 42)

            HStack(spacing: 14) {
                LegendDot(color: Accent.cyan, label: "P 性能核")
                LegendDot(color: Accent.cyan.opacity(0.5), label: "E 能效核")

                Spacer()

                Text("负载")
                    .font(.label(10.5))
                    .foregroundStyle(Ink.textTertiary)
                Text("\(String(format: "%.2f", snapshot.loadAverage.one)) / \(String(format: "%.2f", snapshot.loadAverage.five)) / \(String(format: "%.2f", snapshot.loadAverage.fifteen))")
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Ink.textSecondary)
            }
        }
    }
}

private struct CoreGrid: View {
    var cores: [Double]
    var performanceCores: Int

    private let columns = Array(
        repeating: GridItem(.flexible(minimum: 80), spacing: 16),
        count: 4
    )

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(Array(cores.enumerated()), id: \.offset) { index, value in
                HStack(spacing: 7) {
                    Text(label(for: index))
                        .font(.system(size: 8.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(index < performanceCores ? Accent.cyan.opacity(0.9) : Accent.cyan.opacity(0.55))
                        .frame(width: 19, alignment: .leading)

                    UsageBar(value: value, color: color(for: index), height: 4)

                    Text(Format.percent(value))
                        .font(.system(size: 8.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(Ink.textTertiary)
                        .frame(width: 28, alignment: .trailing)
                }
            }

            if cores.isEmpty {
                Text("正在采样…")
                    .font(.label(11))
                    .foregroundStyle(Ink.textTertiary)
                    .gridCellColumns(4)
            }
        }
    }

    private func label(for index: Int) -> String {
        index < performanceCores ? "P\(index + 1)" : "E\(index - performanceCores + 1)"
    }

    private func color(for index: Int) -> Color {
        index < performanceCores ? Accent.cyan : Accent.cyan.opacity(0.5)
    }
}

struct GPUCard: View {
    var snapshot: SystemSnapshot
    var history: MetricHistory

    private var gpu: GPUSample { snapshot.gpu }

    var body: some View {
        DashboardCard(
            title: "图形处理器",
            subtitle: gpu.coreCount.map { "\($0) 核 · Metal" } ?? "Metal",
            symbol: "square.stack.3d.up.fill",
            accent: Accent.violet,
            trailing: {
                StatusPill(
                    text: gpu.utilization == nil ? "不可用" : "已就绪",
                    color: gpu.utilization == nil ? Ink.textTertiary : Accent.violet
                )
            }
        ) {
            HStack(spacing: 14) {
                ZStack {
                    RingGauge(value: gpu.utilization ?? 0, color: Accent.violet, lineWidth: 8)
                        .frame(width: 78, height: 78)
                    VStack(spacing: 0) {
                        Text(gpu.utilization.map { Format.percent($0) } ?? "—")
                            .font(.metric(20))
                            .foregroundStyle(Ink.textPrimary)
                        Text("GPU")
                            .font(.system(size: 8, weight: .bold))
                            .tracking(1)
                            .foregroundStyle(Ink.textTertiary)
                    }
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(gpu.name.isEmpty ? "Apple GPU" : gpu.name)
                        .font(.label(12, weight: .semibold))
                        .foregroundStyle(Ink.textPrimary)
                        .lineLimit(2)

                    Text("显存 \(Format.bytes(gpu.inUseMemory ?? 0))")
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(Ink.textSecondary)

                    Text("分配 \(Format.bytes(gpu.allocatedMemory ?? 0))")
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(Ink.textTertiary)
                }

                Spacer(minLength: 0)
            }

            VStack(spacing: 10) {
                LabeledBar(label: "渲染器", value: gpu.rendererUtilization ?? 0, color: Accent.violet)
                LabeledBar(label: "Tiler", value: gpu.tilerUtilization ?? 0, color: Accent.violet.opacity(0.6))
            }

            Sparkline(values: history.gpu, color: Accent.violet, fixedMax: 1)
                .frame(height: 30)

            Spacer(minLength: 0)
        }
    }
}

private struct LabeledBar: View {
    var label: String
    var value: Double
    var color: Color

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(label)
                    .font(.label(10))
                    .foregroundStyle(Ink.textTertiary)
                Spacer()
                Text(Format.percent(value))
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Ink.textSecondary)
            }
            UsageBar(value: value, color: color, height: 4)
        }
    }
}

struct MemoryCard: View {
    var snapshot: SystemSnapshot
    var history: MetricHistory
    var isExpanded: Bool = false
    var onToggleDetail: (() -> Void)?

    private var memory: MemorySample { snapshot.memory }

    private var memoryColor: Color {
        switch memory.pressure {
        case .normal: return Accent.mint
        case .warning: return Accent.amber
        case .critical: return Accent.rose
        }
    }

    var body: some View {
        DashboardCard(
            title: "内存",
            subtitle: "统一内存",
            symbol: "memorychip.fill",
            accent: Accent.mint,
            trailing: {
                HStack(spacing: 6) {
                    StatusPill(
                        text: memory.pressure.rawValue,
                        color: memoryColor
                    )

                    if let onToggleDetail {
                        DetailToggleButton(
                            title: "明细",
                            isExpanded: isExpanded,
                            accent: Accent.mint,
                            action: onToggleDetail
                        )
                    }
                }
            }
        ) {
            HStack(spacing: 12) {
                ZStack {
                    RingGauge(value: memory.usage, color: memoryColor, lineWidth: 8)
                        .frame(width: 76, height: 76)
                    Text(Format.percent(memory.usage))
                        .font(.metric(18))
                        .foregroundStyle(Ink.textPrimary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(Format.bytes(memory.used))
                        .font(.metric(18))
                        .foregroundStyle(Ink.textPrimary)
                    Text("共 \(Format.bytes(memory.total))")
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(Ink.textTertiary)
                }

                Spacer(minLength: 0)
            }

            VStack(spacing: 8) {
                InfoRow(label: "活跃", value: Format.bytes(memory.active), monospaced: true)
                InfoRow(label: "已压缩", value: Format.bytes(memory.compressed), monospaced: true)
                InfoRow(
                    label: "交换空间",
                    value: memory.swapTotal > 0
                        ? "\(Format.bytes(memory.swapUsed)) / \(Format.bytes(memory.swapTotal))"
                        : "未使用",
                    monospaced: true
                )
            }

            Sparkline(values: history.memory, color: Accent.mint, fixedMax: 1)
                .frame(height: 26)

            Spacer(minLength: 0)
        }
    }
}

struct DiskCard: View {
    var snapshot: SystemSnapshot
    var history: MetricHistory

    private var disk: DiskSample { snapshot.disk }
    private var volume: VolumeInfo? { disk.primaryVolume }

    var body: some View {
        DashboardCard(
            title: "存储",
            subtitle: "\(disk.volumes.count) 个卷",
            symbol: "internaldrive.fill",
            accent: Accent.amber,
            trailing: {
                StatusPill(
                    text: volume.map { Format.percent($0.usage) } ?? "—",
                    color: volume.map { Accent.forUsage($0.usage) } ?? Ink.textTertiary
                )
            }
        ) {
            HStack(spacing: 16) {
                ZStack {
                    RingGauge(
                        value: volume?.usage ?? 0,
                        color: volume.map { Accent.forUsage($0.usage) } ?? Accent.amber,
                        lineWidth: 9
                    )
                        .frame(width: 86, height: 86)
                    VStack(spacing: 0) {
                        Text(volume.map { Format.percent($0.usage) } ?? "—")
                            .font(.metric(20))
                            .foregroundStyle(Ink.textPrimary)
                        Text("已使用")
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(Ink.textTertiary)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(volume?.name ?? "Macintosh HD")
                        .font(.label(12, weight: .semibold))
                        .foregroundStyle(Ink.textPrimary)
                        .lineLimit(1)
                    Text("可用 \(volume.map { Format.bytes($0.available) } ?? "—")")
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(Ink.textSecondary)
                    Text("共 \(volume.map { Format.bytes($0.total) } ?? "—")")
                        .font(.system(size: 10.5).monospacedDigit())
                        .foregroundStyle(Ink.textTertiary)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Accent.amber)
                        Text(Format.speed(disk.readBytesPerSecond))
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Ink.textSecondary)
                    }
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(Accent.violet)
                        Text(Format.speed(disk.writeBytesPerSecond))
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundStyle(Ink.textSecondary)
                    }
                    Text("读 / 写")
                        .font(.label(9.5))
                        .foregroundStyle(Ink.textTertiary)
                }
            }

            VStack(spacing: 8) {
                ForEach(disk.volumes.prefix(3)) { item in
                    VolumeRow(volume: item)
                }
            }

            HStack(spacing: 12) {
                HStack(spacing: 5) {
                    Text("读")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(Accent.amber)
                    Sparkline(values: history.diskRead, color: Accent.amber)
                        .frame(height: 22)
                }

                HStack(spacing: 5) {
                    Text("写")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(Accent.violet)
                    Sparkline(values: history.diskWrite, color: Accent.violet)
                        .frame(height: 22)
                }
            }

            Spacer(minLength: 0)
        }
    }
}

private struct VolumeRow: View {
    var volume: VolumeInfo

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: volume.isInternal ? "internaldrive" : "externaldrive")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(Ink.textTertiary)
                    Text(volume.name)
                        .font(.label(10.5, weight: .medium))
                        .foregroundStyle(Ink.textSecondary)
                        .lineLimit(1)
                }
                Spacer()
                Text("\(Format.bytes(volume.available)) 可用")
                    .font(.system(size: 9.5).monospacedDigit())
                    .foregroundStyle(Ink.textTertiary)
            }
            UsageBar(
                value: volume.usage,
                color: volume.isInternal ? Accent.forUsage(volume.usage) : Accent.blue,
                height: 3
            )
        }
    }
}

struct NetworkCard: View {
    var snapshot: SystemSnapshot
    var history: MetricHistory
    var isExpanded: Bool = false
    var onToggleDetail: (() -> Void)?

    private var network: NetworkSample { snapshot.network }

    var body: some View {
        DashboardCard(
            title: "网络",
            subtitle: network.interfaceName.isEmpty ? "未连接" : network.interfaceName,
            symbol: "network",
            accent: Accent.blue,
            trailing: {
                HStack(spacing: 6) {
                    StatusPill(
                        text: network.isConnected ? "在线" : "离线",
                        color: network.isConnected ? Accent.blue : Ink.textTertiary
                    )

                    if let onToggleDetail {
                        DetailToggleButton(
                            title: "明细",
                            isExpanded: isExpanded,
                            accent: Accent.blue,
                            action: onToggleDetail
                        )
                    }
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 3) {
                Text(network.localAddress ?? "无 IP 地址")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(Ink.textSecondary)
                    .lineLimit(1)
                Text("总计 ↓ \(Format.bytes(network.receivedTotal)) · ↑ \(Format.bytes(network.sentTotal))")
                    .font(.system(size: 9.5).monospacedDigit())
                    .foregroundStyle(Ink.textTertiary)
            }

            HStack(spacing: 10) {
                Image(systemName: "arrow.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Accent.blue)
                    .frame(width: 12)
                Text(Format.speed(network.downloadBytesPerSecond))
                    .font(.system(size: 15, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Ink.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Sparkline(values: history.networkDown, color: Accent.blue, showsFill: false)
                    .frame(height: 24)
            }

            HStack(spacing: 10) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Accent.cyan)
                    .frame(width: 12)
                Text(Format.speed(network.uploadBytesPerSecond))
                    .font(.system(size: 15, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Ink.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Sparkline(values: history.networkUp, color: Accent.cyan, showsFill: false)
                    .frame(height: 24)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 9))
                Text("实时速率 · 主接口")
                    .font(.label(9.5))
            }
            .foregroundStyle(Ink.textTertiary)
        }
    }
}

struct HealthCard: View {
    var snapshot: SystemSnapshot

    var body: some View {
        DashboardCard(
            title: "电源与温度",
            subtitle: snapshot.battery == nil ? "桌面电源" : "智能电池",
            symbol: "battery.75percent",
            accent: Accent.rose,
            trailing: {
                StatusPill(text: snapshot.thermal.rawValue, color: thermalColor)
            }
        ) {
            if let battery = snapshot.battery {
                HStack(spacing: 12) {
                    ZStack {
                        RingGauge(
                            value: Double(battery.percentage) / 100,
                            color: batteryColor(battery),
                            lineWidth: 8
                        )
                        .frame(width: 74, height: 74)
                        VStack(spacing: 0) {
                            Text("\(battery.percentage)%")
                                .font(.metric(18))
                                .foregroundStyle(Ink.textPrimary)
                            Image(systemName: battery.isCharging ? "bolt.fill" : "battery.100")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(batteryColor(battery))
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(battery.isCharging ? "正在充电" : (battery.isPluggedIn ? "已接通电源" : "电池供电"))
                            .font(.label(11.5, weight: .semibold))
                            .foregroundStyle(Ink.textPrimary)
                        if let minutes = battery.timeRemainingMinutes {
                            Text("剩余 \(minutes / 60) 小时 \(minutes % 60) 分")
                                .font(.system(size: 10).monospacedDigit())
                                .foregroundStyle(Ink.textSecondary)
                        } else if battery.isPluggedIn {
                            Text("电量 \(battery.percentage)% · 已充满或维持")
                                .font(.label(10))
                                .foregroundStyle(Ink.textTertiary)
                        } else {
                            Text("正在计算剩余时间")
                                .font(.label(10))
                                .foregroundStyle(Ink.textTertiary)
                        }
                    }

                    Spacer(minLength: 0)
                }

                VStack(spacing: 7) {
                    InfoRow(label: "循环次数", value: battery.cycleCount.map { "\($0) 次" } ?? "—", monospaced: true)
                    InfoRow(label: "健康度", value: battery.healthPercentage.map { Format.percent($0) } ?? "—", monospaced: true)
                    InfoRow(
                        label: "电池温度",
                        value: battery.temperatureCelsius.map { String(format: "%.1f °C", $0) } ?? "—",
                        monospaced: true
                    )
                }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("接通电源")
                        .font(.metric(24))
                        .foregroundStyle(Ink.textPrimary)
                    Text("此 Mac 未检测到内置电池")
                        .font(.label(10.5))
                        .foregroundStyle(Ink.textTertiary)
                }
            }

            Divider().overlay(Ink.stroke)

            VStack(spacing: 7) {
                InfoRow(label: "热压力", value: snapshot.thermal.rawValue)
                InfoRow(label: "内存压力", value: snapshot.memory.pressure.rawValue)
                InfoRow(label: "已运行", value: Format.uptime(snapshot.uptime))
            }

            Spacer(minLength: 0)
        }
    }

    private var thermalColor: Color {
        switch snapshot.thermal {
        case .nominal: return Accent.mint
        case .fair: return Accent.amber
        case .serious, .critical: return Accent.rose
        }
    }

    private func batteryColor(_ battery: BatterySample) -> Color {
        if battery.isCharging { return Accent.mint }
        if battery.percentage <= 20 { return Accent.rose }
        if battery.percentage <= 40 { return Accent.amber }
        return Accent.mint
    }
}

struct ProcessCard: View {
    var snapshot: SystemSnapshot

    var body: some View {
        DashboardCard(
            title: "进程",
            subtitle: "CPU 占用 Top 6",
            symbol: "list.bullet.rectangle.portrait.fill",
            accent: Accent.mint
        ) {
            HStack {
                Text("进程")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("CPU")
                    .frame(width: 46, alignment: .trailing)
                Text("内存")
                    .frame(width: 62, alignment: .trailing)
            }
            .font(.label(9.5))
            .foregroundStyle(Ink.textTertiary)

            VStack(spacing: 7) {
                if snapshot.processes.isEmpty {
                    HStack {
                        ProgressView()
                            .controlSize(.small)
                        Text("正在采样进程…")
                            .font(.label(10.5))
                            .foregroundStyle(Ink.textTertiary)
                        Spacer()
                    }
                    .frame(height: 150)
                } else {
                    let topProcesses = Array(snapshot.processes.prefix(6))
                    let maxCPU = max(0.01, topProcesses.map(\.cpuUsage).max() ?? 0.01)

                    ForEach(Array(topProcesses.enumerated()), id: \.element.id) { index, process in
                        ProcessRow(
                            index: index,
                            process: process,
                            maxCPU: maxCPU
                        )
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }
}

private struct ProcessRow: View {
    var index: Int
    var process: ProcessSample
    var maxCPU: Double

    var body: some View {
        HStack(spacing: 8) {
            Text(String(format: "%02d", index + 1))
                .font(.system(size: 9, weight: .semibold).monospacedDigit())
                .foregroundStyle(Ink.textTertiary)
                .frame(width: 16, alignment: .leading)

            Text(process.name)
                .font(.label(10.5, weight: .medium))
                .foregroundStyle(Ink.textSecondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            UsageBar(
                value: min(1, process.cpuUsage / maxCPU),
                color: Accent.mint,
                height: 3
            )
            .frame(width: 64)

            Text(String(format: "%.0f%%", process.cpuUsage * 100))
                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                .foregroundStyle(Ink.textSecondary)
                .frame(width: 46, alignment: .trailing)

            Text(Format.bytesShort(process.memoryBytes))
                .font(.system(size: 9.5).monospacedDigit())
                .foregroundStyle(Ink.textTertiary)
                .frame(width: 62, alignment: .trailing)
        }
        .frame(height: 20)
    }
}

struct DeviceCard: View {
    var snapshot: SystemSnapshot

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        DashboardCard(
            title: "设备与系统",
            subtitle: snapshot.modelIdentifier,
            symbol: "laptopcomputer",
            accent: Accent.blue
        ) {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                DeviceStat(label: "芯片", value: snapshot.chipName)
                DeviceStat(label: "内存", value: Format.bytes(snapshot.memory.total))
                DeviceStat(label: "系统", value: snapshot.osVersion)
                DeviceStat(label: "主机名", value: snapshot.hostName.isEmpty ? "—" : snapshot.hostName)
                DeviceStat(label: "运行时间", value: Format.uptime(snapshot.uptime))
                DeviceStat(label: "负载 1 分钟", value: String(format: "%.2f", snapshot.loadAverage.one))
            }

            Divider().overlay(Ink.stroke)

            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(snapshot.memory.pressure == .normal ? Accent.mint : Accent.amber)
                        .frame(width: 5, height: 5)
                    Text("内存 \(snapshot.memory.pressure.rawValue)")
                        .font(.label(10))
                        .foregroundStyle(Ink.textSecondary)
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(snapshot.thermal == .nominal ? Accent.mint : Accent.amber)
                        .frame(width: 5, height: 5)
                    Text("热压力 \(snapshot.thermal.rawValue)")
                        .font(.label(10))
                        .foregroundStyle(Ink.textSecondary)
                }

                Spacer()

                Text(snapshot.battery == nil ? "桌面电源" : "内置电池")
                    .font(.label(10))
                    .foregroundStyle(Ink.textTertiary)
            }

            Spacer(minLength: 0)
        }
    }
}

private struct DeviceStat: View {
    var label: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.label(9.5))
                .foregroundStyle(Ink.textTertiary)
            Text(value)
                .font(.label(11.5, weight: .medium))
                .foregroundStyle(Ink.textPrimary)
                .lineLimit(1)
        }
    }
}
