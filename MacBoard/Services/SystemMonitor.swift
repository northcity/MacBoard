import Foundation
import Observation

@MainActor
@Observable
final class SystemMonitor {
    // 拆分细粒度状态，避免一次采样让整个看板和所有卡片一起重绘。
    private(set) var cpu = CPUSample()
    private(set) var gpu = GPUSample()
    private(set) var memory = MemorySample()
    private(set) var disk = DiskSample()
    private(set) var network = NetworkSample()
    private(set) var battery: BatterySample?
    private(set) var thermal: ThermalSample = .nominal
    private(set) var processes: [ProcessSample] = []

    private(set) var hostName = ""
    private(set) var chipName = ""
    private(set) var modelIdentifier = ""
    private(set) var osVersion = ""
    private(set) var uptime: TimeInterval = 0
    private(set) var loadAverage = LoadAverage.zero

    private(set) var cpuHistory: [Double] = []
    private(set) var gpuHistory: [Double] = []
    private(set) var memoryHistory: [Double] = []
    private(set) var diskReadHistory: [Double] = []
    private(set) var diskWriteHistory: [Double] = []
    private(set) var networkDownHistory: [Double] = []
    private(set) var networkUpHistory: [Double] = []

    private(set) var appMemory: [AppMemoryUsage] = []
    private(set) var appNetwork: [AppNetworkUsage] = []
    private(set) var appNetworkError: String?
    private(set) var appNetworkSampledAt: Date?
    private(set) var isRunning = false

    private let sampler = SystemSampler()
    private let samplingQueue = DispatchQueue(
        label: "com.chenxi.macboard.system-sampler",
        qos: .utility
    )
    private let appNetworkReader = AppNetworkReader()

    private var timer: Timer?
    private var sampleInFlight = false
    private var generation = 0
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

        scheduleSample()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.scheduleSample()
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
        generation += 1
        sampleInFlight = false
    }

    /// 只有展开内存/网络明细时才采集对应的按应用数据。
    func setDetailVisibility(memory: Bool, network: Bool) {
        let memoryBecameVisible = memory && !memoryDetailVisible
        let networkBecameVisible = network && !networkDetailVisible

        memoryDetailVisible = memory
        networkDetailVisible = network

        if memoryBecameVisible {
            appMemory = AppUsageAggregator.memoryGroups(from: processes)
        }
        if networkBecameVisible {
            refreshAppNetwork()
        }
    }

    private func scheduleSample() {
        guard isRunning, !sampleInFlight else { return }
        sampleInFlight = true
        generation += 1
        let currentGeneration = generation
        let sampler = sampler

        samplingQueue.async { [weak self] in
            let output = sampler.read()
            Task { @MainActor [weak self] in
                self?.finishSample(output, generation: currentGeneration)
            }
        }
    }

    private func finishSample(_ output: SystemSampler.Output, generation: Int) {
        guard generation == self.generation else { return }
        sampleInFlight = false
        guard isRunning else { return }
        apply(output.snapshot, didRefreshProcesses: output.didRefreshProcesses)
    }

    private func apply(_ next: SystemSnapshot, didRefreshProcesses: Bool) {
        if hostName != next.hostName { hostName = next.hostName }
        if chipName != next.chipName { chipName = next.chipName }
        if modelIdentifier != next.modelIdentifier { modelIdentifier = next.modelIdentifier }
        if osVersion != next.osVersion { osVersion = next.osVersion }

        cpu = next.cpu
        gpu = next.gpu
        memory = next.memory
        disk = next.disk
        network = next.network
        battery = next.battery
        thermal = next.thermal
        uptime = next.uptime
        loadAverage = next.loadAverage

        cpuHistory = Self.appending(next.cpu.totalUsage, to: cpuHistory)
        gpuHistory = Self.appending(next.gpu.utilization ?? 0, to: gpuHistory)
        memoryHistory = Self.appending(next.memory.usage, to: memoryHistory)
        diskReadHistory = Self.appending(next.disk.readBytesPerSecond, to: diskReadHistory)
        diskWriteHistory = Self.appending(next.disk.writeBytesPerSecond, to: diskWriteHistory)
        networkDownHistory = Self.appending(next.network.downloadBytesPerSecond, to: networkDownHistory)
        networkUpHistory = Self.appending(next.network.uploadBytesPerSecond, to: networkUpHistory)

        if didRefreshProcesses {
            processes = next.processes

            if memoryDetailVisible {
                appMemory = AppUsageAggregator.memoryGroups(from: next.processes)
            }
            if networkDetailVisible {
                refreshAppNetwork()
            }
        }
    }

    private static func appending(
        _ value: Double,
        to values: [Double],
        limit: Int = 90
    ) -> [Double] {
        var next = values
        next.append(value)
        if next.count > limit {
            next.removeFirst(next.count - limit)
        }
        return next
    }

    private func refreshAppNetwork() {
        guard isRunning, networkDetailVisible else { return }

        appNetworkReader.sample { [weak self] raw in
            Task { @MainActor in
                guard let self, self.isRunning, self.networkDetailVisible else { return }
                self.appNetwork = AppUsageAggregator.networkGroups(
                    from: raw.samples,
                    processes: self.processes
                )
                self.appNetworkError = raw.error
                self.appNetworkSampledAt = raw.sampledAt
            }
        }
    }
}
