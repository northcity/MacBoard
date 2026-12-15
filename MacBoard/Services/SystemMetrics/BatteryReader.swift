import Foundation
import IOKit

final class BatteryReader {
    private var service: io_service_t = 0

    deinit {
        if service != 0 {
            IOObjectRelease(service)
        }
    }

    func read() -> BatterySample? {
        if service == 0 {
            service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        }
        guard service != 0 else { return nil }

        var rawProperties: Unmanaged<CFMutableDictionary>?
        let result = IORegistryEntryCreateCFProperties(service, &rawProperties, kCFAllocatorDefault, 0)
        guard
            result == KERN_SUCCESS,
            let rawProperties,
            let properties = rawProperties.takeRetainedValue() as? [String: Any]
        else { return nil }

        var sample = BatterySample()

        let current = Self.int(properties["CurrentCapacity"]) ?? 0
        let maxCapacity = Self.int(properties["MaxCapacity"]) ?? 100
        if maxCapacity > 100 {
            sample.percentage = Int((Double(current) / Double(maxCapacity) * 100).rounded())
        } else {
            sample.percentage = current
        }
        sample.percentage = min(100, max(0, sample.percentage))

        sample.isCharging = Self.bool(properties["IsCharging"]) ?? false
        sample.isPluggedIn = Self.bool(properties["ExternalConnected"]) ?? false

        let remaining = Self.int(properties["TimeRemaining"]) ?? 65535
        if remaining > 0, remaining != 65535 {
            sample.timeRemainingMinutes = remaining
        }

        sample.cycleCount = Self.int(properties["CycleCount"])

        if
            let design = Self.int(properties["DesignCapacity"]), design > 0,
            let nominal = Self.int(properties["NominalChargeCapacity"])
        {
            sample.healthPercentage = min(1, Double(nominal) / Double(design))
        }

        if let temperature = Self.int(properties["Temperature"]), temperature > 0 {
            sample.temperatureCelsius = Double(temperature) / 10 - 273.15
        }

        return sample
    }

    private static func int(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let value = value as? Int { return value }
        return nil
    }

    private static func bool(_ value: Any?) -> Bool? {
        if let number = value as? NSNumber { return number.boolValue }
        if let value = value as? Bool { return value }
        return nil
    }
}
