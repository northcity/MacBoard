import Darwin
import Foundation
import SystemConfiguration

final class NetworkReader {
    private var previousReceived: UInt64?
    private var previousSent: UInt64?
    private var previousDate: Date?
    private var previousInterface: String?

    func read() -> NetworkSample {
        var sample = NetworkSample()
        let interface = primaryInterface() ?? "en0"
        sample.interfaceName = interface

        var addresses = [String: String]()
        var totals = (received: UInt64(0), sent: UInt64(0), found: false)

        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else { return sample }
        defer { freeifaddrs(first) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let current = cursor {
            defer { cursor = current.pointee.ifa_next }
            let flags = Int32(current.pointee.ifa_flags)
            guard flags & IFF_UP != 0 else { continue }
            guard let address = current.pointee.ifa_addr else { continue }
            let name = String(cString: current.pointee.ifa_name)

            if name == interface {
                if address.pointee.sa_family == UInt8(AF_LINK), let data = current.pointee.ifa_data {
                    let networkData = data.assumingMemoryBound(to: if_data.self).pointee
                    totals.received += UInt64(networkData.ifi_ibytes)
                    totals.sent += UInt64(networkData.ifi_obytes)
                    totals.found = true
                }
                if address.pointee.sa_family == UInt8(AF_INET) {
                    addresses[name] = Self.ipAddress(address)
                }
            }
        }

        sample.receivedTotal = totals.received
        sample.sentTotal = totals.sent
        sample.localAddress = addresses[interface] ?? ipv6Address(for: interface)
        sample.isConnected = totals.found && totals.received > 0 || sample.localAddress != nil

        let now = Date()
        defer {
            previousReceived = totals.received
            previousSent = totals.sent
            previousDate = now
            previousInterface = interface
        }

        if
            previousInterface == interface,
            let previousReceived,
            let previousSent,
            let previousDate,
            totals.received >= previousReceived,
            totals.sent >= previousSent
        {
            let interval = now.timeIntervalSince(previousDate)
            if interval > 0 {
                sample.downloadBytesPerSecond = Double(totals.received - previousReceived) / interval
                sample.uploadBytesPerSecond = Double(totals.sent - previousSent) / interval
            }
        }

        return sample
    }

    private func primaryInterface() -> String? {
        guard let store = SCDynamicStoreCreate(nil, "MacBoard" as CFString, nil, nil) else {
            return nil
        }
        let key = "State:/Network/Global/IPv4" as CFString
        guard
            let dictionary = SCDynamicStoreCopyValue(store, key) as? [String: Any],
            let interface = dictionary["PrimaryInterface"] as? String
        else { return nil }
        return interface
    }

    private func ipv6Address(for interface: String) -> String? {
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else { return nil }
        defer { freeifaddrs(first) }

        var cursor: UnsafeMutablePointer<ifaddrs>? = first
        while let current = cursor {
            defer { cursor = current.pointee.ifa_next }
            guard String(cString: current.pointee.ifa_name) == interface else { continue }
            guard let address = current.pointee.ifa_addr else { continue }
            guard address.pointee.sa_family == UInt8(AF_INET6) else { continue }
            let ip = Self.ipAddress(address)
            if !ip.hasPrefix("fe80:") { return ip }
        }
        return nil
    }

    private static func ipAddress(_ address: UnsafeMutablePointer<sockaddr>) -> String {
        var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        let length = socklen_t(address.pointee.sa_len)
        let result = getnameinfo(
            address,
            length,
            &host,
            socklen_t(host.count),
            nil,
            0,
            NI_NUMERICHOST
        )
        guard result == 0 else { return "" }
        return String(cString: host)
    }
}
