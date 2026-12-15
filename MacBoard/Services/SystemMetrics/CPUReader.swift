import Darwin

final class CPUReader {
    private var previousCounters: [[UInt32]] = []

    func read() -> CPUSample {
        var sample = CPUSample()

        var cpuInfo: processor_info_array_t?
        var cpuInfoCount: mach_msg_type_number_t = 0
        var cpuCount: natural_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &cpuCount,
            &cpuInfo,
            &cpuInfoCount
        )

        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return sample
        }

        defer {
            let address = vm_address_t(bitPattern: info)
            let size = vm_size_t(cpuInfoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, address, size)
        }

        let counters = info.withMemoryRebound(
            to: processor_cpu_load_info.self,
            capacity: Int(cpuCount)
        ) { pointer -> [[UInt32]] in
            (0..<Int(cpuCount)).map { index in
                let load = pointer[index].cpu_ticks
                return [load.0, load.1, load.2, load.3]
            }
        }

        sample.logicalCores = Int(cpuCount)
        sample.performanceCores = Self.sysctlInt("hw.perflevel0.physicalcpu") ?? 0
        sample.efficiencyCores = Self.sysctlInt("hw.perflevel1.physicalcpu") ?? 0

        if previousCounters.count != counters.count {
            previousCounters = counters
            sample.perCore = Array(repeating: 0, count: counters.count)
            return sample
        }

        var totalUser: Double = 0
        var totalSystem: Double = 0
        var totalIdle: Double = 0
        var totalAll: Double = 0
        var perCore: [Double] = []
        perCore.reserveCapacity(counters.count)

        for index in counters.indices {
            let previous = previousCounters[index]
            let current = counters[index]

            let user = Double(Self.delta(previous[0], current[0]))
            let system = Double(Self.delta(previous[1], current[1]))
            let idle = Double(Self.delta(previous[2], current[2]))
            let nice = Double(Self.delta(previous[3], current[3]))

            let busy = user + system + nice
            let all = busy + idle
            perCore.append(all > 0 ? min(1, busy / all) : 0)

            totalUser += user + nice
            totalSystem += system
            totalIdle += idle
            totalAll += all
        }

        previousCounters = counters

        sample.perCore = perCore
        sample.userUsage = totalAll > 0 ? totalUser / totalAll : 0
        sample.systemUsage = totalAll > 0 ? totalSystem / totalAll : 0
        sample.totalUsage = totalAll > 0 ? (totalUser + totalSystem) / totalAll : 0
        return sample
    }

    private static func delta(_ previous: UInt32, _ current: UInt32) -> UInt32 {
        current >= previous ? current - previous : UInt32.max - previous + current + 1
    }

    static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return Int(value)
    }

    static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        return String(cString: buffer)
    }
}
