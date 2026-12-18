import Foundation
import IOKit

final class DiskReader {
    private var previousRead: UInt64?
    private var previousWrite: UInt64?
    private var previousDate: Date?
    private var cachedVolumes: [VolumeInfo] = []
    private var volumeSampleCount = 0

    func read() -> DiskSample {
        var sample = DiskSample()
        // 卷容量不需要每 2 秒都枚举文件系统，约 10 秒刷新一次即可。
        volumeSampleCount += 1
        if cachedVolumes.isEmpty || volumeSampleCount % 5 == 1 {
            cachedVolumes = readVolumes()
        }
        sample.volumes = cachedVolumes
        readThroughput(into: &sample)
        return sample
    }

    private func readVolumes() -> [VolumeInfo] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeIsInternalKey,
            .volumeIsLocalKey,
            .volumeIsBrowsableKey,
            .volumeIsRootFileSystemKey
        ]

        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        var volumes: [VolumeInfo] = []

        for url in urls {
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            guard values.volumeIsLocal == true, values.volumeIsBrowsable != false else { continue }
            guard let total = values.volumeTotalCapacity, total > 0 else { continue }

            let isRoot = values.volumeIsRootFileSystem == true
            let isInternal = values.volumeIsInternal == true

            // 内置 APFS 容器会挂载多个卷，只保留根卷，避免容量重复计算。
            if isInternal && !isRoot { continue }

            let available = UInt64(
                max(0, values.volumeAvailableCapacityForImportantUsage ?? Int64(total))
            )

            volumes.append(
                VolumeInfo(
                    name: values.volumeName ?? url.lastPathComponent,
                    path: url.path,
                    total: UInt64(total),
                    available: min(UInt64(total), available),
                    isInternal: isInternal,
                    isRoot: isRoot
                )
            )
        }

        return volumes.sorted { lhs, rhs in
            if lhs.isRoot != rhs.isRoot { return lhs.isRoot }
            if lhs.isInternal != rhs.isInternal { return lhs.isInternal }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
    }

    private func readThroughput(into sample: inout DiskSample) {
        var totals = (read: UInt64(0), write: UInt64(0))

        guard let matching = IOServiceMatching("IOBlockStorageDriver") else { return }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return
        }
        defer { IOObjectRelease(iterator) }

        while true {
            let service = IOIteratorNext(iterator)
            if service == 0 { break }
            defer { IOObjectRelease(service) }

            guard
                let raw = IORegistryEntryCreateCFProperty(
                    service,
                    "Statistics" as CFString,
                    kCFAllocatorDefault,
                    0
                )?.takeRetainedValue(),
                let statistics = raw as? [String: Any]
            else { continue }

            totals.read += Self.uint64(statistics["Bytes (Read)"])
            totals.write += Self.uint64(statistics["Bytes (Write)"])
        }

        let now = Date()
        defer {
            previousRead = totals.read
            previousWrite = totals.write
            previousDate = now
        }

        guard
            let previousRead,
            let previousWrite,
            let previousDate,
            totals.read >= previousRead,
            totals.write >= previousWrite
        else { return }

        let interval = now.timeIntervalSince(previousDate)
        guard interval > 0 else { return }

        sample.readBytesPerSecond = Double(totals.read - previousRead) / interval
        sample.writeBytesPerSecond = Double(totals.write - previousWrite) / interval
    }

    private static func uint64(_ value: Any?) -> UInt64 {
        if let number = value as? NSNumber { return number.uint64Value }
        if let value = value as? UInt64 { return value }
        if let value = value as? Int { return UInt64(max(0, value)) }
        return 0
    }
}
