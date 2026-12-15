import Darwin
import Foundation

final class MemoryReader {
    func read() -> MemorySample {
        var sample = MemorySample()
        sample.total = ProcessInfo.processInfo.physicalMemory

        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let page = UInt64(pageSize)

        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size
        )

        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }

        if result == KERN_SUCCESS {
            sample.active = UInt64(statistics.active_count) * page
            sample.inactive = UInt64(statistics.inactive_count) * page
            sample.wired = UInt64(statistics.wire_count) * page
            sample.compressed = UInt64(statistics.compressor_page_count) * page
            sample.free = UInt64(statistics.free_count) * page

            let used = sample.active + sample.wired + sample.compressed
            sample.used = min(sample.total, used)
        }

        readSwap(into: &sample)
        sample.pressure = readPressure()
        return sample
    }

    private func readSwap(into sample: inout MemorySample) {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return }
        sample.swapUsed = usage.xsu_used
        sample.swapTotal = usage.xsu_total
    }

    private func readPressure() -> MemoryPressure {
        var level: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else {
            return .normal
        }
        switch level {
        case 2: return .warning
        case 4: return .critical
        default: return .normal
        }
    }
}
