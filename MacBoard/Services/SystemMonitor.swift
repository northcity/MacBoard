import Foundation
import Observation

@MainActor
@Observable
final class SystemMonitor {
    private(set) var snapshot = SystemSnapshot()
    private(set) var history = MetricHistory()
    private(set) var appMemory: [AppMemoryUsage] = []
    private(set) var appNetwork: [AppNetworkUsage] = []
    private(set) var appNetworkError: String?
    private(set) var appNetworkSampledAt: Date?
    private(set) var isRunning = false

    private let cpuReader = CPUReader()
    private let gpuReader = GPUReader()
    private let memoryReader = MemoryReader()
    private let diskReader = DiskReader()
    private let networkReader = NetworkReader()
    private let batteryReader = BatteryReader()
    private let processReader = ProcessReader()
    private let appNetworkReader = AppNetworkReader()

    private var timer: Timer?
    private var sampleCount = 0
    private var staticInfoLoaded = false
    private var memoryDetailVisible = false
    private var networkDetailVisible = false

    /// 看板窗口可见时才运行系统采样；窗口关闭或被完全遮挡时自动停止。
    func setActive(_ active: Bool) {
        if active {
            start()
        } else {
            stop()
        }
    }

    func start(interval: TimeInterval = 2.0) {
        guard !isRunning else { return }
        isRunning = true

        sample()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.sample()
            }
        }
        timer.tolerance = interval * 0.15
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }

    /// 只有展开内存/网络明细时才采集对应的按应用数据。
    func setDetailVisibility(memory: Bool, network: Bool) {
        let memoryBecameVisible = memory && !memoryDetailVisible
        let networkBecameVisible = network && !networkDetailVisible

        memoryDetailVisible = memory
        networkDetailVisible = network

        if memoryBecameVisible {
            appMemory = AppUsageAggregator.memoryGroups(from: snapshot.processes)
        }
        if networkBecameVisible {
            refreshAppNetwork()
        }
    }

    private func sample() {
        sampleCount += 1
        var next = SystemSnapshot()
        next.timestamp = Date()

        if !staticInfoLoaded {
            next.hostName = SystemInfoReader.hostName()
            next.chipName = SystemInfoReader.chipName()
            next.modelIdentifier = SystemInfoReader.modelIdentifier()
            next.osVersion = SystemInfoReader.osVersion()
            staticInfoLoaded = true
        } else {
            next.hostName = snapshot.hostName
            next.chipName = snapshot.chipName
            next.modelIdentifier = snapshot.modelIdentifier
            next.osVersion = snapshot.osVersion
        }

        next.cpu = cpuReader.read()
        next.gpu = gpuReader.read()
        if next.gpu.name.isEmpty {
            next.gpu.name = next.chipName
        }
        next.memory = memoryReader.read()
        next.disk = diskReader.read()
        next.network = networkReader.read()
        next.battery = batteryReader.read()
        next.thermal = SystemInfoReader.thermalState()
        next.uptime = ProcessInfo.processInfo.systemUptime
        next.loadAverage = SystemInfoReader.loadAverage()

        // 进程扫描较重，每 2 个采样周期（约 4 秒）刷新一次。
        if sampleCount % 2 == 1 {
            let processes = processReader.read()
            next.processes = processes

            if memoryDetailVisible {
                appMemory = AppUsageAggregator.memoryGroups(from: processes)
            }
            if networkDetailVisible {
                refreshAppNetwork()
            }
        } else {
            next.processes = snapshot.processes
        }

        snapshot = next
        history.append(next)
    }

    private func refreshAppNetwork() {
        guard isRunning, networkDetailVisible else { return }

        appNetworkReader.sample { [weak self] raw in
            Task { @MainActor in
                guard let self, self.isRunning, self.networkDetailVisible else { return }
                self.appNetwork = AppUsageAggregator.networkGroups(
                    from: raw.samples,
                    processes: self.snapshot.processes
                )
                self.appNetworkError = raw.error
                self.appNetworkSampledAt = raw.sampledAt
            }
        }
    }
}
