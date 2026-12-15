import Foundation

enum SystemInfoReader {
    static func chipName() -> String {
        CPUReader.sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
    }

    static func modelIdentifier() -> String {
        CPUReader.sysctlString("hw.model") ?? ""
    }

    static func osVersion() -> String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        if version.patchVersion > 0 {
            return "macOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        }
        return "macOS \(version.majorVersion).\(version.minorVersion)"
    }

    static func hostName() -> String {
        let name = Host.current().localizedName ?? ProcessInfo.processInfo.hostName
        return name.replacingOccurrences(of: ".local", with: "")
    }

    static func loadAverage() -> LoadAverage {
        var values = [Double](repeating: 0, count: 3)
        guard getloadavg(&values, 3) == 3 else { return .zero }
        return LoadAverage(one: values[0], five: values[1], fifteen: values[2])
    }

    static func thermalState() -> ThermalSample {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return .nominal
        case .fair: return .fair
        case .serious: return .serious
        case .critical: return .critical
        @unknown default: return .nominal
        }
    }
}
