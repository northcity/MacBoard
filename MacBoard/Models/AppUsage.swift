import Foundation

/// 按应用聚合后的内存占用。
struct AppMemoryUsage: Identifiable {
    var id: String
    var name: String
    var bundlePath: String?
    var pids: [Int32]
    var memoryBytes: UInt64
    var canQuit: Bool
    var isApp: Bool

    var processCount: Int { pids.count }
}

/// 按应用聚合后的网络流量。
struct AppNetworkUsage: Identifiable {
    var id: String
    var name: String
    var bundlePath: String?
    var pids: [Int32]
    var downloadBytesPerSecond: Double
    var uploadBytesPerSecond: Double
    var downloadTotal: UInt64
    var uploadTotal: UInt64
    var isApp: Bool

    var processCount: Int { pids.count }
    var totalBytesPerSecond: Double { downloadBytesPerSecond + uploadBytesPerSecond }
    var totalBytes: UInt64 { downloadTotal + uploadTotal }
}

/// nettop 采样出的单进程数据。
struct PIDNetworkSample {
    var pid: Int32
    var name: String
    var downloadBytesPerSecond: Double
    var uploadBytesPerSecond: Double
    var downloadTotal: UInt64
    var uploadTotal: UInt64
}

struct AppNetworkRawSnapshot {
    var samples: [PIDNetworkSample] = []
    var error: String?
    var sampledAt: Date?
}
