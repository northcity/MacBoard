import Foundation

struct SystemSnapshot {
    var timestamp = Date()

    var cpu = CPUSample()
    var gpu = GPUSample()
    var memory = MemorySample()
    var disk = DiskSample()
    var network = NetworkSample()
    var battery: BatterySample?
    var thermal: ThermalSample = .nominal
    var processes: [ProcessSample] = []

    var uptime: TimeInterval = 0
    var loadAverage: LoadAverage = .zero
    var hostName = ""
    var chipName = ""
    var modelIdentifier = ""
    var osVersion = ""
}

struct CPUSample {
    var totalUsage: Double = 0
    var userUsage: Double = 0
    var systemUsage: Double = 0
    var perCore: [Double] = []
    var performanceCores = 0
    var efficiencyCores = 0
    var logicalCores = 0
}

struct GPUSample {
    var name: String = ""
    var coreCount: Int?
    var utilization: Double?
    var rendererUtilization: Double?
    var tilerUtilization: Double?
    var inUseMemory: UInt64?
    var allocatedMemory: UInt64?
}

struct MemorySample {
    var total: UInt64 = 0
    var used: UInt64 = 0
    var active: UInt64 = 0
    var inactive: UInt64 = 0
    var wired: UInt64 = 0
    var compressed: UInt64 = 0
    var free: UInt64 = 0
    var swapUsed: UInt64 = 0
    var swapTotal: UInt64 = 0
    var pressure: MemoryPressure = .normal

    var usage: Double {
        guard total > 0 else { return 0 }
        return min(1, Double(used) / Double(total))
    }
}

enum MemoryPressure: String {
    case normal = "正常"
    case warning = "偏高"
    case critical = "紧张"

    var level: Int {
        switch self {
        case .normal: return 0
        case .warning: return 1
        case .critical: return 2
        }
    }
}

struct DiskSample {
    var volumes: [VolumeInfo] = []
    var readBytesPerSecond: Double = 0
    var writeBytesPerSecond: Double = 0

    var primaryVolume: VolumeInfo? {
        volumes.first(where: { $0.isRoot }) ?? volumes.first
    }

    var totalCapacity: UInt64 { volumes.filter(\.isInternal).reduce(0) { $0 + $1.total } }
    var availableCapacity: UInt64 { volumes.filter(\.isInternal).reduce(0) { $0 + $1.available } }
}

struct VolumeInfo: Identifiable, Hashable {
    var id: String { path }
    var name: String
    var path: String
    var total: UInt64
    var available: UInt64
    var isInternal: Bool
    var isRoot: Bool

    var used: UInt64 { total >= available ? total - available : 0 }
    var usage: Double {
        guard total > 0 else { return 0 }
        return min(1, Double(used) / Double(total))
    }
}

struct NetworkSample {
    var interfaceName: String = ""
    var downloadBytesPerSecond: Double = 0
    var uploadBytesPerSecond: Double = 0
    var receivedTotal: UInt64 = 0
    var sentTotal: UInt64 = 0
    var localAddress: String?
    var isConnected = false
}

struct BatterySample {
    var percentage: Int = 0
    var isCharging = false
    var isPluggedIn = false
    var timeRemainingMinutes: Int?
    var cycleCount: Int?
    var healthPercentage: Double?
    var temperatureCelsius: Double?
}

enum ThermalSample: String {
    case nominal = "正常"
    case fair = "偏温"
    case serious = "较热"
    case critical = "过热"

    var level: Int {
        switch self {
        case .nominal: return 0
        case .fair: return 1
        case .serious: return 2
        case .critical: return 3
        }
    }
}

struct ProcessSample: Identifiable {
    var id: Int32 { pid }
    var pid: Int32
    var name: String
    var executablePath: String
    var cpuUsage: Double
    var memoryBytes: UInt64
}

struct LoadAverage {
    var one: Double = 0
    var five: Double = 0
    var fifteen: Double = 0

    static let zero = LoadAverage()
}

struct MetricHistory {
    var cpu: [Double] = []
    var gpu: [Double] = []
    var memory: [Double] = []
    var diskRead: [Double] = []
    var diskWrite: [Double] = []
    var networkDown: [Double] = []
    var networkUp: [Double] = []

    mutating func append(_ snapshot: SystemSnapshot, limit: Int = 90) {
        append(snapshot.cpu.totalUsage, to: &cpu, limit: limit)
        append(snapshot.gpu.utilization ?? 0, to: &gpu, limit: limit)
        append(snapshot.memory.usage, to: &memory, limit: limit)
        append(snapshot.disk.readBytesPerSecond, to: &diskRead, limit: limit)
        append(snapshot.disk.writeBytesPerSecond, to: &diskWrite, limit: limit)
        append(snapshot.network.downloadBytesPerSecond, to: &networkDown, limit: limit)
        append(snapshot.network.uploadBytesPerSecond, to: &networkUp, limit: limit)
    }

    private func append(_ value: Double, to array: inout [Double], limit: Int) {
        array.append(value)
        if array.count > limit {
            array.removeFirst(array.count - limit)
        }
    }
}
