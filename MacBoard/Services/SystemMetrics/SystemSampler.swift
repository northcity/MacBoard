import Foundation

/// 在后台串行队列中运行的系统采样器，避免阻塞主线程。
final class SystemSampler {
    struct Output {
        var snapshot: SystemSnapshot
        var didRefreshProcesses: Bool
    }

    private let cpuReader = CPUReader()
    private let gpuReader = GPUReader()
    private let memoryReader = MemoryReader()
    private let diskReader = DiskReader()
    private let networkReader = NetworkReader()
    private let batteryReader = BatteryReader()
    private let processReader = ProcessReader()

    private var sampleCount = 0
    private var staticInfoLoaded = false
    private var hostName = ""
    private var chipName = ""
    private var modelIdentifier = ""
    private var osVersion = ""
    private var processes: [ProcessSample] = []

    func read() -> Output {
        sampleCount += 1
        var next = SystemSnapshot()
        next.timestamp = Date()

        if !staticInfoLoaded {
            hostName = SystemInfoReader.hostName()
            chipName = SystemInfoReader.chipName()
            modelIdentifier = SystemInfoReader.modelIdentifier()
            osVersion = SystemInfoReader.osVersion()
            staticInfoLoaded = true
        }
        next.hostName = hostName
        next.chipName = chipName
        next.modelIdentifier = modelIdentifier
        next.osVersion = osVersion

        next.cpu = cpuReader.read()
        next.gpu = gpuReader.read()
        if next.gpu.name.isEmpty {
            next.gpu.name = chipName
        }
        next.memory = memoryReader.read()
        next.disk = diskReader.read()
        next.network = networkReader.read()
        next.battery = batteryReader.read()
        next.thermal = SystemInfoReader.thermalState()
        next.uptime = ProcessInfo.processInfo.systemUptime
        next.loadAverage = SystemInfoReader.loadAverage()

        // 进程扫描较重，每 2 个采样周期（约 4 秒）刷新一次。
        let refreshProcesses = sampleCount % 2 == 1
        if refreshProcesses {
            processes = processReader.read()
        }
        next.processes = processes

        return Output(snapshot: next, didRefreshProcesses: refreshProcesses)
    }
}
