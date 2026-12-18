import SwiftUI

private enum DashboardDetail {
    case memory
    case network
}

struct DashboardView: View {
    var model: AppModel

    @Environment(\.openWindow) private var openWindow
    @State private var expandedDetail: DashboardDetail?

    var body: some View {
        ZStack {
            Ink.background

            RadialGradient(
                colors: [Accent.cyan.opacity(0.07), .clear],
                center: .topLeading,
                startRadius: 0,
                endRadius: 720
            )
            .allowsHitTesting(false)

            RadialGradient(
                colors: [Accent.violet.opacity(0.055), .clear],
                center: .topTrailing,
                startRadius: 0,
                endRadius: 680
            )
            .allowsHitTesting(false)

            DotGrid()

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        DashboardHeader(monitor: model.monitor)

                        HeroStrip(monitor: model.monitor)

                        QuotaSection(quota: model.quota, settings: model.settings)

                        systemGrid

                        footer
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 18)
                    .padding(.bottom, 20)
                    .frame(maxWidth: 1440)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.never)
                .onChange(of: expandedDetail) { oldValue, newValue in
                    model.monitor.setDetailVisibility(
                        memory: newValue == .memory,
                        network: newValue == .network
                    )

                    if let newValue {
                        let anchor = newValue == .memory ? "memory-detail" : "network-detail"
                        DispatchQueue.main.async {
                            withAnimation(.snappy(duration: 0.3)) {
                                proxy.scrollTo(anchor, anchor: .top)
                            }
                        }
                    } else if let oldValue {
                        let anchor = oldValue == .memory ? "memory-card" : "network-card"
                        DispatchQueue.main.async {
                            withAnimation(.snappy(duration: 0.3)) {
                                proxy.scrollTo(anchor, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
        .frame(minWidth: 1060, minHeight: 680)
        .background(
            WindowConfigurator(
                isFloating: model.settings.alwaysOnTop,
                onVisibilityChange: { visible in
                    model.monitor.setActive(visible)
                }
            )
        )
        .onAppear {
            model.monitor.setActive(true)
            model.monitor.setDetailVisibility(
                memory: expandedDetail == .memory,
                network: expandedDetail == .network
            )
        }
        .onDisappear {
            model.monitor.setActive(false)
            model.monitor.setDetailVisibility(memory: false, network: false)
        }
        .navigationTitle("看板")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    model.settings.alwaysOnTop.toggle()
                } label: {
                    Label(
                        model.settings.alwaysOnTop ? "取消置顶" : "窗口置顶",
                        systemImage: model.settings.alwaysOnTop ? "pin.fill" : "pin"
                    )
                }
                .help(model.settings.alwaysOnTop ? "取消窗口置顶" : "让窗口保持在其他窗口上方")
            }

            ToolbarItem(placement: .primaryAction) {
                Button {
                    model.quota.refreshAll()
                } label: {
                    Label("刷新额度", systemImage: "arrow.clockwise")
                }
                .help("刷新 API 额度")
            }

            ToolbarItem(placement: .primaryAction) {
                SettingsLink {
                    Label("设置", systemImage: "gearshape")
                }
                .help("打开设置")
            }
        }
    }

    private func toggleDetail(_ detail: DashboardDetail) {
        withAnimation(.snappy(duration: 0.28)) {
            expandedDetail = expandedDetail == detail ? nil : detail
        }
    }

    private var systemGrid: some View {
        VStack(spacing: 14) {
            GeometryReader { proxy in
                let gap: CGFloat = 14
                let unit = max(0, (proxy.size.width - gap * 3) / 4)

                HStack(spacing: gap) {
                    CPUCard(monitor: model.monitor)
                        .frame(width: unit * 2 + gap)
                    GPUCard(monitor: model.monitor)
                        .frame(width: unit)
                    MemoryCard(
                        monitor: model.monitor,
                        isExpanded: expandedDetail == .memory,
                        onToggleDetail: { toggleDetail(.memory) }
                    )
                    .id("memory-card")
                    .frame(width: unit)
                }
            }
            .frame(height: 320)

            if expandedDetail == .memory {
                MemoryDetailPanel(
                    monitor: model.monitor,
                    onClose: { toggleDetail(.memory) }
                )
                .id("memory-detail")
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            GeometryReader { proxy in
                let gap: CGFloat = 14
                let unit = max(0, (proxy.size.width - gap * 3) / 4)

                HStack(spacing: gap) {
                    DiskCard(monitor: model.monitor)
                        .frame(width: unit * 2 + gap)
                    NetworkCard(
                        monitor: model.monitor,
                        isExpanded: expandedDetail == .network,
                        onToggleDetail: { toggleDetail(.network) }
                    )
                    .id("network-card")
                    .frame(width: unit)
                    HealthCard(monitor: model.monitor)
                        .frame(width: unit)
                }
            }
            .frame(height: 340)

            if expandedDetail == .network {
                NetworkDetailPanel(
                    monitor: model.monitor,
                    onClose: { toggleDetail(.network) }
                )
                .id("network-detail")
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            GeometryReader { proxy in
                let gap: CGFloat = 14
                let unit = max(0, (proxy.size.width - gap * 3) / 4)

                HStack(spacing: gap) {
                    ProcessCard(monitor: model.monitor)
                        .frame(width: unit * 2 + gap)
                    DeviceCard(monitor: model.monitor)
                        .frame(width: unit * 2 + gap)
                }
            }
            .frame(height: 300)
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            StatusPill(text: "实时监控", color: Accent.mint)
            Text("系统指标每 2 秒刷新")
                .font(.label(10.5))
                .foregroundStyle(Ink.textTertiary)

            Spacer()

            Text("额度每 \(model.settings.quotaRefreshMinutes) 分钟自动刷新")
                .font(.label(10.5))
                .foregroundStyle(Ink.textTertiary)
        }
        .padding(.top, 4)
    }
}

private struct DashboardHeader: View {
    var monitor: SystemMonitor

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Accent.cyan.opacity(0.22), Accent.violet.opacity(0.16)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Accent.cyan.opacity(0.28), lineWidth: 1)
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Accent.cyan)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 3) {
                Text("MacBoard")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(Ink.textPrimary)

                HStack(spacing: 6) {
                    Text(monitor.hostName.isEmpty ? "本机" : monitor.hostName)
                    Text("·")
                    Text(monitor.chipName.isEmpty ? "Apple Silicon" : monitor.chipName)
                    Text("·")
                    Text(monitor.osVersion)
                }
                .font(.label(11))
                .foregroundStyle(Ink.textTertiary)
                .lineLimit(1)
            }

            Spacer(minLength: 12)

            StatusPill(text: "已运行 \(Format.uptime(monitor.uptime))", color: Accent.blue, showsDot: false)
            StatusPill(text: monitor.thermal.rawValue, color: thermalColor(monitor.thermal))

            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Format.clock(context.date))
                        .font(.metric(22, weight: .medium))
                        .foregroundStyle(Ink.textPrimary)
                    Text(Format.weekdayDate(context.date))
                        .font(.label(10.5))
                        .foregroundStyle(Ink.textTertiary)
                }
                .frame(width: 112, alignment: .trailing)
            }
        }
        .padding(.horizontal, 2)
    }

    private func thermalColor(_ thermal: ThermalSample) -> Color {
        switch thermal {
        case .nominal: return Accent.mint
        case .fair: return Accent.amber
        case .serious: return Accent.rose
        case .critical: return Accent.rose
        }
    }
}

private struct HeroStrip: View {
    var monitor: SystemMonitor

    var body: some View {
        HStack(spacing: 0) {
            MetricHero(
                label: "CPU",
                value: Format.percent(monitor.cpu.totalUsage),
                detail: "负载 \(String(format: "%.2f", monitor.loadAverage.one))",
                values: monitor.cpuHistory,
                color: Accent.cyan,
                fixedMax: 1
            )
            .padding(.trailing, 18)

            VerticalDivider()

            MetricHero(
                label: "GPU",
                value: monitor.gpu.utilization.map { Format.percent($0) } ?? "—",
                detail: monitor.gpu.name.isEmpty ? "独立显卡" : shortGPUName,
                values: monitor.gpuHistory,
                color: Accent.violet,
                fixedMax: 1
            )
            .padding(.horizontal, 18)

            VerticalDivider()

            MetricHero(
                label: "内存",
                value: Format.bytes(monitor.memory.used),
                detail: "\(Format.percent(monitor.memory.usage)) · \(Format.bytes(monitor.memory.total))",
                values: monitor.memoryHistory,
                color: monitor.memory.pressure == .normal
                    ? Accent.mint
                    : (monitor.memory.pressure == .warning ? Accent.amber : Accent.rose),
                fixedMax: 1,
                fraction: monitor.memory.usage
            )
            .padding(.horizontal, 18)

            VerticalDivider()

            MetricHero(
                label: "磁盘",
                value: monitor.disk.primaryVolume.map { Format.bytes($0.used) } ?? "—",
                detail: monitor.disk.primaryVolume.map {
                    "\(Format.percent($0.usage)) · \(Format.bytes($0.total))"
                } ?? "无卷",
                values: [],
                color: Accent.forUsage(monitor.disk.primaryVolume?.usage ?? 0),
                fixedMax: 1,
                fraction: monitor.disk.primaryVolume?.usage ?? 0
            )
            .padding(.horizontal, 18)

            VerticalDivider()

            MetricHero(
                label: "网络",
                value: Format.speed(monitor.network.downloadBytesPerSecond),
                detail: "↑ \(Format.speed(monitor.network.uploadBytesPerSecond))",
                values: monitor.networkDownHistory,
                color: Accent.blue,
                fixedMax: nil
            )
            .padding(.leading, 18)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .cardSurface(cornerRadius: 20)
    }

    private var shortGPUName: String {
        monitor.gpu.name
            .replacingOccurrences(of: "Apple ", with: "")
    }
}

private struct DotGrid: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 26
            let dot = Path(ellipseIn: CGRect(x: 0, y: 0, width: 1.4, height: 1.4))
            var y: CGFloat = 12
            while y < size.height {
                var x: CGFloat = 12
                while x < size.width {
                    context.fill(dot.offsetBy(dx: x, dy: y), with: .color(Ink.grid))
                    x += spacing
                }
                y += spacing
            }
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }
}
