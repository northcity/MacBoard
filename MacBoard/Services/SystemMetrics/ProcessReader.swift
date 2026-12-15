import Darwin
import Foundation

final class ProcessReader {
    private struct Previous {
        var cpuTicks: UInt64
        var memory: UInt64
        var name: String
        var lastSeen: UInt64
    }

    private var previous: [Int32: Previous] = [:]
    private var previousTimestamp: UInt64 = 0

    func read() -> [ProcessSample] {
        let now = mach_absolute_time()
        let elapsedTicks = previousTimestamp == 0 ? 0 : now &- previousTimestamp
        var samples: [ProcessSample] = []
        var next: [Int32: Previous] = [:]

        var count = proc_listallpids(nil, 0)
        guard count > 0 else { return [] }

        var pids = [pid_t](repeating: 0, count: Int(count))
        count = pids.withUnsafeMutableBytes { raw in
            proc_listallpids(raw.baseAddress, Int32(raw.count))
        }

        for pid in pids.prefix(Int(count)) where pid > 0 {
            var info = proc_taskinfo()
            let size = Int32(MemoryLayout<proc_taskinfo>.size)
            guard proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, size) == size else { continue }

            let path = Self.executablePath(for: pid)
            let name = Self.name(for: pid, path: path)
            let cpuTicks = info.pti_total_user + info.pti_total_system
            // phys_footprint 与活动监视器口径一致，包含压缩内存；
            // 取不到时退回 resident size。
            let memory = Self.physicalFootprint(for: pid) ?? info.pti_resident_size

            var usage: Double = 0
            if let old = previous[pid], elapsedTicks > 0, cpuTicks >= old.cpuTicks {
                usage = Double(cpuTicks - old.cpuTicks) / Double(elapsedTicks)
            }

            next[pid] = Previous(cpuTicks: cpuTicks, memory: memory, name: name, lastSeen: now)
            samples.append(
                ProcessSample(
                    pid: pid,
                    name: name,
                    executablePath: path,
                    cpuUsage: usage,
                    memoryBytes: memory
                )
            )
        }

        // 清理已退出进程，避免字典无限增长。
        previous = next.filter { now &- $0.value.lastSeen < 10_000_000_000 }
        previousTimestamp = now

        return samples.sorted { lhs, rhs in
            if abs(lhs.cpuUsage - rhs.cpuUsage) > 0.001 {
                return lhs.cpuUsage > rhs.cpuUsage
            }
            return lhs.memoryBytes > rhs.memoryBytes
        }
    }

    private static func name(for pid: pid_t, path: String) -> String {
        var buffer = [CChar](repeating: 0, count: 256)
        let length = proc_name(pid, &buffer, UInt32(buffer.count))
        if length > 0 {
            return String(cString: buffer)
        }

        if !path.isEmpty {
            return URL(fileURLWithPath: path).lastPathComponent
        }
        return "进程 \(pid)"
    }

    private static func executablePath(for pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return "" }
        return String(cString: buffer)
    }

    private static func physicalFootprint(for pid: pid_t) -> UInt64? {
        var info = rusage_info_v6()
        let result = withUnsafeMutablePointer(to: &info) { infoPointer in
            infoPointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { pointer in
                proc_pid_rusage(pid, RUSAGE_INFO_V6, pointer)
            }
        }
        guard result == 0 else { return nil }
        return info.ri_phys_footprint
    }
}
