import Foundation
import IOKit

final class GPUReader {
    func read() -> GPUSample {
        var sample = GPUSample()

        guard let matching = IOServiceMatching("IOAccelerator") else { return sample }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return sample
        }
        defer { IOObjectRelease(iterator) }

        var bestUtilization = -1.0

        while true {
            let service = IOIteratorNext(iterator)
            if service == 0 { break }
            defer { IOObjectRelease(service) }

            guard
                let raw = IORegistryEntryCreateCFProperty(
                    service,
                    "PerformanceStatistics" as CFString,
                    kCFAllocatorDefault,
                    0
                )?.takeRetainedValue(),
                let statistics = raw as? [String: Any]
            else { continue }

            let utilization = Self.number(statistics["Device Utilization %"]) ?? 0
            guard utilization >= bestUtilization else { continue }
            bestUtilization = utilization

            sample.utilization = utilization / 100
            sample.rendererUtilization = (Self.number(statistics["Renderer Utilization %"]) ?? 0) / 100
            sample.tilerUtilization = (Self.number(statistics["Tiler Utilization %"]) ?? 0) / 100
            sample.inUseMemory = UInt64(max(0, Self.number(statistics["In use system memory"]) ?? 0))
            sample.allocatedMemory = UInt64(max(0, Self.number(statistics["Alloc system memory"]) ?? 0))

            if
                let nameRaw = IORegistryEntryCreateCFProperty(
                    service,
                    "model" as CFString,
                    kCFAllocatorDefault,
                    0
                )?.takeRetainedValue(),
                let name = nameRaw as? String
            {
                sample.name = name
            }

            if let cores = Self.number(
                IORegistryEntryCreateCFProperty(
                    service,
                    "gpu-core-count" as CFString,
                    kCFAllocatorDefault,
                    0
                )?.takeRetainedValue()
            ) {
                sample.coreCount = Int(cores)
            }
        }

        return sample
    }

    private static func number(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let value = value as? Double { return value }
        if let value = value as? Int { return Double(value) }
        if let value = value as? Int64 { return Double(value) }
        return nil
    }
}
